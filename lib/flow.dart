import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'format.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Money flow kit: gate → amount → confirm → auth → result (rules.md, object-model.md).

/// Cross-area navigation hooks, set once in main.dart so areas don't import each other.
class Nav {
  static void Function(BuildContext, Tx) txDetail = (_, _) {};
  static void Function(BuildContext) linkSource = (_) {};
  static void Function(BuildContext) limits = (_) {};
  static void Function(BuildContext) onboarding = (_) {};
  static void Function(BuildContext) history = (_) {};
}

/// Shows the active gate at the entry point. Returns true when the action may continue.
Future<bool> passGate(BuildContext context) async {
  final g = store.gate;
  if (g == null) return true;
  final (title, body, action) = gateText[g]!;
  final go = await confirmDialog(
    context,
    title: title,
    body: body,
    ok: action ?? 'Đã hiểu',
    cancel: action == null ? null : 'Để sau',
  );
  if (go && context.mounted && action != null) {
    g == Gate.noSource ? Nav.linkSource(context) : Nav.onboarding(context);
  }
  return false;
}

/// Digits only, live dot grouping: "1250000" -> "1.250.000".
class MoneyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (trimmed.length > 12) return oldValue;
    final text = trimmed.isEmpty
        ? ''
        : vnd(int.parse(trimmed)).replaceAll(' ₫', '');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

int parseMoney(String s) => int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0;

/// Amount step. Validates min, per-transaction max, balance and monthly limit before Next.
class AmountStep extends StatefulWidget {
  const AmountStep({
    super.key,
    required this.title,
    required this.type,
    required this.header,
    required this.onNext,
    this.showSource = false,
    this.showMessage = false,
    this.defaultMessage = '',
    this.initialAmount,
    this.fixedAmount = false,
  });
  final String title;
  final TxType type;
  final Widget header; // counterparty / source summary above the amount
  final bool showSource, showMessage, fixedAmount;
  final String defaultMessage;
  final int? initialAmount;
  final void Function(
    BuildContext context,
    int amount,
    String message,
    FundingSource? source,
  )
  onNext;

  @override
  State<AmountStep> createState() => _AmountStepState();
}

class _AmountStepState extends State<AmountStep> {
  late final _amount = TextEditingController(
    text: widget.initialAmount == null
        ? ''
        : vnd(widget.initialAmount!).replaceAll(' ₫', ''),
  );
  late final _message = TextEditingController(text: widget.defaultMessage);
  late FundingSource? _source = store.defaultSource;

  bool get _out => widget.type != TxType.topup;

  String? _error(int amount) {
    final now = DateTime.now();
    if (amount == 0) return null;
    if (amount < minAmount(widget.type)) {
      return 'Số tiền tối thiểu ${vnd(minAmount(widget.type))}';
    }
    if (widget.type == TxType.bankTransfer && amount > bankMaxPerTx) {
      return 'Tối đa ${vnd(bankMaxPerTx)} mỗi giao dịch';
    }
    final fee = feeFor(widget.type, amount, store.freeSlotsLeft(now));
    if (_out && amount + fee > store.available) {
      return 'Số dư khả dụng không đủ (${vnd(store.available)})';
    }
    final room = remainingFor(
      widget.type,
      store.txs,
      now,
      essential: widget.type == TxType.bill,
    );
    if (room != null && amount > room) {
      return 'Vượt hạn mức tháng. Còn lại ${vnd(room < 0 ? 0 : room)}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final amount = parseMoney(_amount.text);
    final err = _error(amount);
    final fee = feeFor(
      widget.type,
      amount,
      store.freeSlotsLeft(DateTime.now()),
    );
    return AppPage(
      title: widget.title,
      large: false,
      bottom: PrimaryButton(
        'Tiếp tục',
        onPressed: amount == 0 || err != null
            ? null
            : () => widget.onNext(
                context,
                amount,
                _message.text.trim(),
                widget.showSource ? _source : null,
              ),
      ),
      children: [
        widget.header,
        const SizedBox(height: 12),
        WCard(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(inset, 14, inset, 4),
                  child: Text('Số tiền', style: subStyle(tk)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(inset, 0, inset, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoTextField(
                          controller: _amount,
                          enabled: !widget.fixedAmount,
                          autofocus:
                              !widget.fixedAmount &&
                              widget.initialAmount == null,
                          keyboardType: TextInputType.number,
                          inputFormatters: [MoneyFormatter()],
                          placeholder: '0',
                          decoration: null,
                          padding: EdgeInsets.zero,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            color: tk.fg,
                            fontFeatures: tabular,
                          ),
                          placeholderStyle: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            color: tk.line,
                          ),
                        ),
                      ),
                      Text(
                        '₫',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          color: tk.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        if (err != null)
          Note(err, color: tk.danger)
        else if (_out)
          Note(
            'Số dư khả dụng ${vnd(store.available)}'
            '${usesFreeSlot(widget.type) && amount > 0 ? (fee == 0 ? ' · Miễn phí' : ' · Phí ${vnd(fee)}') : ''}',
          ),
        if (err != null && err.startsWith('Vượt hạn mức'))
          Padding(
            padding: const EdgeInsets.only(left: edge + inset - 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                onPressed: () => Nav.limits(context),
                child: const Text(
                  'Xem hạn mức',
                  style: TextStyle(fontSize: 15),
                ),
              ),
            ),
          ),
        if (widget.showSource) ...[
          SectionHeader(widget.type == TxType.topup ? 'Nạp từ' : 'Rút về'),
          WCard(
            children: [
              for (final s in store.sources)
                Row2(
                  leading: IconDisc(
                    s.isCard
                        ? CupertinoIcons.creditcard
                        : CupertinoIcons.building_2_fill,
                  ),
                  title: s.bankName,
                  subtitle:
                      '${s.isCard ? 'Thẻ ghi nợ' : 'Tài khoản'} •••• ${s.last4}',
                  chevron: false,
                  onTap: () => setState(() => _source = s),
                  trailing: Icon(
                    _source == s ? CupertinoIcons.checkmark_alt : null,
                    color: tk.accent,
                    semanticLabel: _source == s ? 'Đã chọn' : null,
                  ),
                ),
            ],
          ),
        ],
        if (widget.showMessage) ...[
          const SectionHeader('Lời nhắn'),
          WCard(
            children: [
              Field(
                controller: _message,
                placeholder: 'Không bắt buộc',
                maxLength: 50,
              ),
            ],
          ),
          Note('${_message.text.length}/50 ký tự'),
        ],
      ],
    );
  }
}

/// Confirm step: amount, fee, total, source, counterparty, and which auth will be asked.
class ConfirmPage extends StatelessWidget {
  const ConfirmPage(this.draft, {super.key, this.extra = const []});
  final Draft draft;
  final List<Widget> extra; // area-specific rows, e.g. holder name

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final now = DateTime.now();
    final slots = store.freeSlotsLeft(now);
    final fee = feeFor(draft.type, draft.amount, slots);
    final method = requiredAuth(
      draft.type,
      draft.amount,
      store.dayCounter(now),
    );
    final source = store.sources
        .where((s) => s.id == draft.sourceId)
        .firstOrNull;
    final authNote = method == AuthMethod.faceMatch
        ? (draft.type == TxType.qrMerchant || draft.type == TxType.bill
              ? 'Cần xác thực khuôn mặt vì giao dịch trên ${vnd(merchantFaceThreshold)}'
              : draft.amount > pinMaxPerTx
              ? 'Cần xác thực khuôn mặt vì giao dịch trên ${vnd(pinMaxPerTx)}'
              : 'Cần xác thực khuôn mặt vì tổng giao dịch hôm nay vượt ${vnd(pinMaxPerDay)}')
        : 'Xác thực bằng mã PIN${store.deviceBiometric ? ' hoặc Face ID' : ''}';
    return AppPage(
      title: 'Xác nhận',
      large: false,
      bottom: PrimaryButton('Xác nhận', onPressed: () => _go(context, method)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(edge, 8, edge, 20),
          child: Column(
            children: [
              Text(typeLabel[draft.type]!, style: subStyle(tk)),
              const SizedBox(height: 4),
              Text(
                vnd(draft.amount),
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  color: tk.fg,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ),
        WCard(
          indent: inset,
          children: [
            DetailRow(
              draft.type == TxType.topup
                  ? 'Nạp từ'
                  : draft.type == TxType.withdraw
                  ? 'Rút về'
                  : 'Đến',
              draft.counterpartyDetail.isEmpty
                  ? draft.counterparty
                  : '${draft.counterparty}\n${draft.counterpartyDetail}',
            ),
            ...extra,
            if (draft.message.isNotEmpty) DetailRow('Lời nhắn', draft.message),
            DetailRow(
              'Phí',
              usesFreeSlot(draft.type)
                  ? (fee == 0
                        ? 'Miễn phí (còn ${slots - 1 < 0 ? 0 : slots - 1} lượt trong tháng)'
                        : vnd(fee))
                  : 'Miễn phí',
            ),
            if (draft.type != TxType.topup)
              DetailRow(
                'Nguồn tiền',
                source == null || draft.type == TxType.withdraw
                    ? 'Ví'
                    : source.label,
              ),
            DetailRow(
              draft.type == TxType.topup ? 'Tổng nạp' : 'Tổng trừ ví',
              vnd(draft.amount + fee),
              strong: true,
            ),
          ],
        ),
        Note(authNote, color: method == AuthMethod.faceMatch ? tk.warn : null),
      ],
    );
  }

  Future<void> _go(BuildContext context, AuthMethod method) async {
    final used = await authenticate(context, method);
    if (used == null || !context.mounted) return;
    final tx = store.commit(draft, used);
    unawaited(HapticFeedback.mediumImpact());
    Navigator.of(context)
        .pushReplacement(CupertinoPageRoute(builder: (_) => ResultPage(tx)));
  }
}

/// Opens the step-up sheet. Returns the method that approved, or null when cancelled.
Future<AuthMethod?> authenticate(
  BuildContext context,
  AuthMethod required, {
  String title = 'Xác thực giao dịch',
}) {
  return showCupertinoModalPopup<AuthMethod>(
    context: context,
    builder: (_) => required == AuthMethod.faceMatch
        ? const _FaceSheet()
        : _PinSheet(title: title),
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tk.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: double.infinity,
                minHeight: 56,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    // Clears Hủy so a large-text title wraps instead of sliding under it.
                    padding: const EdgeInsets.symmetric(
                      horizontal: 88,
                      vertical: 8,
                    ),
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: tk.fg,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    child: CupertinoButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Hủy'),
                    ),
                  ),
                ],
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// 6-dot PIN entry with an on-screen keypad. Reused by onboarding and Change PIN.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onComplete,
    this.message,
    this.messageColor,
    this.enabled = true,
  });

  /// Return false to shake and clear (wrong PIN).
  final FutureOr<bool> Function(String pin) onComplete;
  final String? message;
  final Color? messageColor;
  final bool enabled;
  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';

  Future<void> _tap(String d) async {
    if (!widget.enabled || _pin.length >= 6) return;
    setState(() => _pin += d);
    if (_pin.length == 6) {
      final ok = await widget.onComplete(_pin);
      if (!ok && mounted) {
        unawaited(HapticFeedback.heavyImpact());
        setState(() => _pin = '');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    Widget key(
      String label, {
      VoidCallback? onTap,
      String? semantic,
      Widget? child,
    }) => Expanded(
      child: Semantics(
        button: true,
        label: semantic ?? label,
        excludeSemantics: true,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 60),
          onPressed: onTap,
          child:
              child ??
              Text(
                label,
                // Like the system passcode keypad, digits keep their size.
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w400,
                  color: tk.fg,
                ),
              ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: 'Đã nhập ${_pin.length} trên 6 số',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? tk.fg : null,
                    border: Border.all(color: tk.muted, width: 1.5),
                  ),
                ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: Text(
              widget.message ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: widget.messageColor ?? tk.muted,
              ),
            ),
          ),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Row(
              children: [for (final d in row) key(d, onTap: () => _tap(d))],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Row(
            children: [
              const Expanded(child: SizedBox()),
              key('0', onTap: () => _tap('0')),
              key(
                '',
                semantic: 'Xóa',
                onTap: () => setState(
                  () => _pin = _pin.isEmpty
                      ? ''
                      : _pin.substring(0, _pin.length - 1),
                ),
                child: Icon(CupertinoIcons.delete_left, color: tk.fg, size: 26),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PinSheet extends StatefulWidget {
  const _PinSheet({required this.title});
  final String title;
  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  static int _wrong =
      0; // shared across sheets: 5 wrong attempts lock PIN entry
  static DateTime? _lockedUntil;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final locked =
        _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);
    final left = pinMaxAttempts - _wrong;
    return _SheetFrame(
      title: widget.title,
      child: Column(
        children: [
          Text('Nhập mã PIN 6 số', style: subStyle(tk)),
          const SizedBox(height: 16),
          PinPad(
            enabled: !locked,
            message: locked
                ? 'Nhập sai quá $pinMaxAttempts lần. Thử lại sau ${hhmm(_lockedUntil!)}'
                : _wrong > 0
                ? 'Mã PIN không đúng. Còn $left lần thử'
                : null,
            messageColor: tk.danger,
            onComplete: (p) {
              // Prototype: a wallet without a stored PIN accepts any 6 digits.
              if (store.pin.isEmpty || p == store.pin) {
                _wrong = 0;
                Navigator.pop(context, AuthMethod.pin);
                return true;
              }
              setState(() {
                _wrong++;
                if (_wrong >= pinMaxAttempts) {
                  _lockedUntil = DateTime.now().add(
                    const Duration(minutes: 30),
                  );
                  _wrong = 0;
                }
              });
              return false;
            },
          ),
          if (store.deviceBiometric && !locked)
            CupertinoButton(
              onPressed: () async {
                await Future<void>.delayed(const Duration(milliseconds: 600));
                if (context.mounted) {
                  Navigator.pop(context, AuthMethod.deviceBiometric);
                }
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.viewfinder),
                  SizedBox(width: 6),
                  Text('Dùng Face ID'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FaceSheet extends StatefulWidget {
  const _FaceSheet();
  @override
  State<_FaceSheet> createState() => _FaceSheetState();
}

class _FaceSheetState extends State<_FaceSheet> {
  bool _scanning = false;

  Future<void> _scan() async {
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) Navigator.pop(context, AuthMethod.faceMatch);
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return _SheetFrame(
      title: 'Xác thực khuôn mặt',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(edge, 8, edge, 8),
        child: Column(
          children: [
            Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tk.card,
                border: Border.all(
                  color: _scanning ? tk.accent : tk.line,
                  width: 4,
                ),
              ),
              child: _scanning
                  ? const CupertinoActivityIndicator(radius: 18)
                  : Icon(
                      CupertinoIcons.person_crop_circle,
                      size: 96,
                      color: tk.muted,
                    ),
            ),
            const SizedBox(height: 20),
            Text(
              _scanning
                  ? 'Đang so khớp với ảnh trên CCCD…'
                  : 'Đưa khuôn mặt vào khung tròn, giữ máy ngang tầm mắt.',
              textAlign: TextAlign.center,
              style: bodyStyle(tk),
            ),
            const SizedBox(height: 20),
            PrimaryButton('Bắt đầu', onPressed: _scanning ? null : _scan),
          ],
        ),
      ),
    );
  }
}

/// Result step. Pending shows its ETA and what happens if it fails.
class ResultPage extends StatelessWidget {
  const ResultPage(this.tx, {super.key});
  final Tx tx;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final pending = tx.status == TxStatus.pending;
    final eta = tx.createdAt.add(
      Duration(minutes: tx.pendingReason == 'biller_settling' ? 120 : 30),
    );
    return AppPage(
      title: '',
      large: false,
      leading: const SizedBox(),
      bottom: Column(
        children: [
          PrimaryButton(
            'Xong',
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
          const SizedBox(height: 8),
          CupertinoButton(
            onPressed: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              Nav.txDetail(context, tx);
            },
            child: const Text('Xem chi tiết giao dịch'),
          ),
        ],
      ),
      children: [
        const SizedBox(height: 24),
        Center(
          child: IconDisc(
            pending ? CupertinoIcons.clock_fill : CupertinoIcons.checkmark_alt,
            color: pending ? tk.warn : tk.positive,
            size: 88,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            pending
                ? '${typeLabel[tx.type]} đang xử lý'
                : '${typeLabel[tx.type]} thành công',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: tk.fg,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            vnd(tx.amount),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: tk.fg,
              fontFeatures: tabular,
            ),
          ),
        ),
        if (pending)
          Padding(
            padding: const EdgeInsets.fromLTRB(edge + 8, 12, edge + 8, 0),
            child: Text(
              'Dự kiến xong trước ${hhmm(eta)}. Nếu không thành công, tiền tự hoàn về ví và bạn sẽ nhận thông báo.',
              textAlign: TextAlign.center,
              style: subStyle(tk).copyWith(color: tk.warn),
            ),
          ),
        const SizedBox(height: 24),
        WCard(
          indent: inset,
          children: [
            DetailRow(tx.isIn ? 'Từ' : 'Đến', tx.counterparty),
            if (tx.fee > 0) DetailRow('Phí', vnd(tx.fee)),
            DetailRow(
              'Thời gian',
              '${hhmm(tx.createdAt)} · ${ddmmyyyy(tx.createdAt)}',
            ),
            DetailRow('Mã giao dịch', tx.id),
          ],
        ),
      ],
    );
  }
}
