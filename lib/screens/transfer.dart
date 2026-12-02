import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../flow.dart';
import '../format.dart';
import '../rules.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'pay.dart';

// Area A: Chuyển tiền, Chuyển đến ví, Chuyển đến ngân hàng, Nhận tiền.

/// Chooser. Callers have already passed the gate.
void openTransfer(BuildContext context) => push(context, const _TransferPage());

void openTransferWallet(BuildContext context, {Contact? contact}) =>
    contact == null
    ? push(context, const _WalletRecipientPage())
    : _walletAmount(context, contact);

void openTransferBank(
  BuildContext context, {
  BankRecipient? recipient,
  int? amount,
  String? message,
}) => recipient == null
    ? push(context, const _BankRecipientPage())
    : _bankAmount(context, recipient, amount: amount, message: message);

/// Receive is gated only by suspended and locked (rules.md, decisions 2026-11-17).
void openReceive(BuildContext context) {
  final g =
      store.walletStatus == WalletStatus.suspended ||
          store.kyc == KycStatus.idExpired
      ? Gate.suspended
      : store.walletStatus == WalletStatus.locked
      ? Gate.locked
      : null;
  if (g == null) {
    push(context, const _ReceivePage());
    return;
  }
  final (title, body, _) = gateText[g]!;
  confirmDialog(context, title: title, body: body, ok: 'Đã hiểu');
}

// ── Helpers ───────────────────────────────────────

const _banks = [
  ('Vietcombank', 'VCB'),
  ('VietinBank', 'VTB'),
  ('BIDV', 'BIDV'),
  ('Techcombank', 'TCB'),
  ('MB Bank', 'MB'),
  ('ACB', 'ACB'),
];

const _accented =
    'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
final _plainOf =
    '${'a' * 17}${'e' * 11}${'i' * 5}${'o' * 17}${'u' * 11}${'y' * 5}d';

/// Lowercase without Vietnamese diacritics (seed strings are NFC, one code unit per letter).
String _plain(String s) {
  assert(_accented.length == _plainOf.length);
  return s.toLowerCase().split('').map((ch) {
    final i = _accented.indexOf(ch);
    return i < 0 ? ch : _plainOf[i];
  }).join();
}

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Neutral text monogram in place of a bank logo.
class _BankMono extends StatelessWidget {
  const _BankMono(this.bankName);
  final String bankName;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final mono =
        _banks.where((b) => b.$1 == bankName).firstOrNull?.$2 ??
        bankName.substring(0, 2).toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tk.bg,
        shape: BoxShape.circle,
        border: Border.all(color: tk.line),
      ),
      child: Text(
        mono,
        textScaler: TextScaler.noScaling, // a logo stand-in inside a fixed disc
        style: TextStyle(
          fontSize: mono.length > 3 ? 10 : 12,
          fontWeight: FontWeight.w700,
          color: tk.muted,
        ),
      ),
    );
  }
}

Widget _contactRow(BuildContext context, Contact c, {bool tappable = true}) =>
    Row2(
      leading: Avatar(c.initials),
      title: c.name,
      subtitle: c.hasWallet ? 'Ví · ${c.phone}' : 'Chưa dùng ví · ${c.phone}',
      onTap: c.hasWallet && tappable ? () => _walletAmount(context, c) : null,
    );

Widget _bankRow(BuildContext context, BankRecipient r) => Row2(
  leading: _BankMono(r.bankName),
  title: r.holderName,
  subtitle: r.masked,
  onTap: () => _bankAmount(context, r),
);

// ── Chuyển tiền (chooser) ─────────────────────────

class _TransferPage extends StatelessWidget {
  const _TransferPage();
  @override
  Widget build(BuildContext context) => Watch(
    builder: (context) {
      // Recent recipients from history first, then saved bank recipients and wallet contacts.
      final seen = <String>{};
      final rows = <Widget>[];
      for (final t in store.sorted) {
        if (rows.length >= 4) break;
        if (!seen.add(t.counterparty)) continue;
        if (t.type == TxType.p2pOut) {
          final c = store.contacts
              .where((c) => c.name == t.counterparty && c.hasWallet)
              .firstOrNull;
          if (c != null) rows.add(_contactRow(context, c));
        } else if (t.type == TxType.bankTransfer) {
          final r = store.bankRecipients
              .where((r) => r.holderName == t.counterparty)
              .firstOrNull;
          if (r != null) rows.add(_bankRow(context, r));
        }
      }
      final extraBanks = store.bankRecipients
          .where((r) => seen.add(r.holderName))
          .take(2);
      final extraWallets = store.contacts
          .where((c) => c.hasWallet && seen.add(c.name))
          .take(2);
      rows
        ..addAll(extraBanks.map((r) => _bankRow(context, r)))
        ..addAll(extraWallets.map((c) => _contactRow(context, c)));

      return AppPage(
        title: 'Chuyển tiền',
        children: [
          WCard(
            children: [
              Row2(
                leading: const IconDisc(CupertinoIcons.person_fill),
                title: 'Đến ví',
                subtitle: 'Số điện thoại hoặc danh bạ',
                onTap: () => openTransferWallet(context),
              ),
              Row2(
                leading: const IconDisc(CupertinoIcons.building_2_fill),
                title: 'Đến ngân hàng',
                subtitle: 'Số tài khoản',
                onTap: () => openTransferBank(context),
              ),
              Row2(
                leading: const IconDisc(CupertinoIcons.qrcode_viewfinder),
                title: 'Quét mã VietQR',
                subtitle: 'Quét mã của người nhận',
                onTap: () => openScan(context),
              ),
            ],
          ),
          if (rows.isNotEmpty) ...[
            const SectionHeader('Người nhận gần đây'),
            WCard(children: rows),
          ],
        ],
      );
    },
  );
}

// ── Chuyển đến ví ─────────────────────────────────

void _walletAmount(BuildContext context, Contact c) => push(
  context,
  AmountStep(
    title: 'Chuyển đến ví',
    type: TxType.p2pOut,
    showMessage: true,
    defaultMessage: '${store.firstName} chuyển tiền',
    header: WCard(children: [_contactRow(context, c, tappable: false)]),
    onNext: (context, amount, message, _) => push(
      context,
      ConfirmPage(
        Draft(
          type: TxType.p2pOut,
          amount: amount,
          counterparty: c.name,
          counterpartyDetail: c.phone,
          message: message,
        ),
      ),
    ),
  ),
);

class _WalletRecipientPage extends StatefulWidget {
  const _WalletRecipientPage();
  @override
  State<_WalletRecipientPage> createState() => _WalletRecipientPageState();
}

class _WalletRecipientPageState extends State<_WalletRecipientPage> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final q = _plain(_query.text.trim());
    final qDigits = _digits(q);
    final found = store.contacts
        .where(
          (c) =>
              q.isEmpty ||
              _plain(c.name).contains(q) ||
              (qDigits.isNotEmpty && _digits(c.phone).contains(qDigits)),
        )
        .toList();
    return AppPage(
      title: 'Chuyển đến ví',
      large: false,
      children: [
        WCard(
          children: [
            Field(
              controller: _query,
              placeholder: 'Tên hoặc số điện thoại',
              autofocus: true,
              prefix: Padding(
                padding: const EdgeInsets.only(left: inset),
                child: Icon(CupertinoIcons.search, size: 20, color: tk.muted),
              ),
            ),
          ],
        ),
        SectionHeader(q.isEmpty ? 'Danh bạ' : 'Kết quả'),
        if (found.isEmpty)
          const Note('Không tìm thấy người nhận trong danh bạ.')
        else
          WCard(children: [for (final c in found) _contactRow(context, c)]),
      ],
    );
  }
}

// ── Chuyển đến ngân hàng ──────────────────────────

void _bankAmount(
  BuildContext context,
  BankRecipient r, {
  int? amount,
  String? message,
}) => push(
  context,
  AmountStep(
    title: 'Chuyển đến ngân hàng',
    type: TxType.bankTransfer,
    showMessage: true,
    defaultMessage: message ?? '',
    initialAmount: amount,
    header: WCard(
      children: [
        Row2(
          leading: _BankMono(r.bankName),
          title: r.holderName,
          subtitle: r.masked,
        ),
      ],
    ),
    onNext: (context, amount, message, _) => push(
      context,
      ConfirmPage(
        Draft(
          type: TxType.bankTransfer,
          amount: amount,
          counterparty: r.holderName,
          counterpartyDetail: r.masked,
          message: message,
        ),
      ),
    ),
  ),
);

/// Simulated name lookup: ends 0000 → not found, ends 9999 → timeout (null holder, error text).
(String?, String?) _lookup(String bank, String account) {
  if (account.endsWith('0000')) {
    return (
      null,
      'Không tìm thấy tài khoản. Kiểm tra lại ngân hàng và số tài khoản.',
    );
  }
  if (account.endsWith('9999')) {
    return (null, 'Ngân hàng không phản hồi. Vui lòng thử lại sau.');
  }
  final saved = store.bankRecipients
      .where((r) => r.bankName == bank && r.accountNumber == account)
      .firstOrNull;
  if (saved != null) return (saved.holderName, null);
  // Deterministic fake holder: one of the full-name contacts (the first 30 seed names).
  final names = store.contacts.take(30).toList();
  final name =
      names[int.parse(account.substring(account.length - 3)) % names.length]
          .name;
  return (_plain(name).toUpperCase(), null);
}

class _BankRecipientPage extends StatefulWidget {
  const _BankRecipientPage();
  @override
  State<_BankRecipientPage> createState() => _BankRecipientPageState();
}

class _BankRecipientPageState extends State<_BankRecipientPage> {
  final _account = TextEditingController();
  String? _bank, _holder, _error;
  bool _checking = false;
  int _run = 0; // drops a lookup result when inputs changed meanwhile

  @override
  void initState() {
    super.initState();
    _account.addListener(_reset);
  }

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _run++;
    _holder = _error = null;
    _checking = false;
  });

  bool get _valid =>
      _bank != null && _account.text.length >= 6 && _account.text.length <= 19;

  Future<void> _check() async {
    final run = ++_run;
    setState(() => _checking = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted || run != _run) return;
    final (holder, error) = _lookup(_bank!, _account.text);
    setState(() {
      _checking = false;
      _holder = holder;
      _error = error;
    });
  }

  Future<void> _pickBank() async {
    final tk = Tokens.of(context);
    final picked = await showSheet<String>(
      context,
      title: 'Chọn ngân hàng',
      builder: (c) => ListView(
        padding: const EdgeInsets.only(top: 8),
        children: [
          WCard(
            children: [
              for (final (name, _) in _banks)
                Row2(
                  leading: _BankMono(name),
                  title: name,
                  chevron: false,
                  onTap: () => Navigator.pop(c, name),
                  trailing: Icon(
                    _bank == name ? CupertinoIcons.checkmark_alt : null,
                    color: tk.accent,
                    semanticLabel: _bank == name ? 'Đã chọn' : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    if (picked != null && picked != _bank) {
      _bank = picked;
      _reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final holder = _holder;
    return AppPage(
      title: 'Chuyển đến ngân hàng',
      large: false,
      bottom: holder != null
          ? PrimaryButton(
              'Tiếp tục',
              onPressed: () => _bankAmount(
                context,
                BankRecipient('new', _bank!, _account.text, holder),
              ),
            )
          : PrimaryButton(
              'Kiểm tra',
              onPressed: _valid && !_checking ? _check : null,
            ),
      children: [
        const SectionHeader('Người nhận mới'),
        WCard(
          indent: inset,
          children: [
            Row2(
              leading: _bank == null ? null : _BankMono(_bank!),
              title: _bank ?? 'Chọn ngân hàng',
              subtitle: _bank == null ? null : 'Ngân hàng',
              onTap: _pickBank,
            ),
            Field(
              controller: _account,
              placeholder: 'Số tài khoản',
              keyboardType: TextInputType.number,
              maxLength: 19,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            if (_checking)
              Padding(
                padding: const EdgeInsets.all(inset),
                child: Row(
                  children: [
                    const CupertinoActivityIndicator(),
                    const SizedBox(width: 12),
                    Text('Đang kiểm tra tài khoản…', style: subStyle(tk)),
                  ],
                ),
              ),
            if (holder != null)
              DetailRow('Chủ tài khoản', holder, strong: true),
          ],
        ),
        if (_error != null)
          Note(_error!, color: tk.danger)
        else if (holder == null && !_checking)
          const Note('Số tài khoản gồm 6 đến 19 chữ số.'),
        const SectionHeader('Người nhận đã lưu'),
        WCard(
          children: [
            for (final r in store.bankRecipients) _bankRow(context, r),
          ],
        ),
      ],
    );
  }
}

// ── Nhận tiền ─────────────────────────────────────

class _ReceivePage extends StatefulWidget {
  const _ReceivePage();
  @override
  State<_ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<_ReceivePage> {
  bool _vietQr = false;
  int? _amount;

  Future<void> _setAmount() async {
    final v = await showSheet<int>(
      context,
      title: 'Đặt số tiền',
      builder: (c) => _AmountSheet(initial: _amount),
    );
    if (v != null) setState(() => _amount = v);
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final wallet = store.walletNumber;
    final virtualAccount = '88${_digits(wallet)}'; // VietQR form: virtual account at the Vietcombank BIN
    final payload = _vietQr
        ? 'vietqr|970436|$virtualAccount|${_amount ?? ''}'
        : 'wallet|$wallet|${_amount ?? ''}';
    // shortcut: confirmations only, no image export or share sheet; wire platform share when the demo needs it.
    void done(String title) => confirmDialog(context, title: title);
    return AppPage(
      title: 'Nhận tiền',
      large: false,
      bottom: Row(
        children: [
          Expanded(
            child: SecondaryButton(
              'Lưu ảnh',
              onPressed: () => done('Đã lưu ảnh mã vào thư viện'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              'Chia sẻ',
              onPressed: () => done('Đã sao chép liên kết nhận tiền'),
            ),
          ),
        ],
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: edge),
          child: CupertinoSlidingSegmentedControl<bool>(
            groupValue: _vietQr,
            onValueChanged: (v) => setState(() => _vietQr = v ?? false),
            children: const {
              false: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Ví'),
              ),
              true: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('VietQR'),
              ),
            },
          ),
        ),
        const SizedBox(height: 12),
        WCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(inset, 20, inset, 20),
              child: Column(
                children: [
                  Text('Mã nhận tiền', style: subStyle(tk)),
                  const SizedBox(height: 16),
                  Semantics(
                    image: true,
                    label:
                        'Mã nhận tiền ${_vietQr ? 'VietQR' : 'ví'}${_amount == null ? '' : ', ${vnd(_amount!)}'}',
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: CustomPaint(
                        size: const Size.square(216),
                        painter: _QrPainter(payload),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _vietQr ? _plain(store.name).toUpperCase() : store.name,
                    textAlign: TextAlign.center,
                    style: titleStyle(tk),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _vietQr ? 'Vietcombank · $virtualAccount' : 'Ví $wallet',
                    textAlign: TextAlign.center,
                    style: subStyle(tk).copyWith(fontFeatures: tabular),
                  ),
                  if (_amount != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      vnd(_amount!),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: tk.fg,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        Note(
          _vietQr
              ? 'Ứng dụng ngân hàng nào cũng quét được mã này. Tiền về ví của bạn.'
              : 'Người dùng ví quét mã này để chuyển đến ví của bạn.',
        ),
        const SizedBox(height: 12),
        WCard(
          children: [
            Row2(
              leading: const IconDisc(CupertinoIcons.number),
              title: _amount == null ? 'Đặt số tiền' : 'Đổi số tiền',
              subtitle: _amount == null ? 'Không bắt buộc' : vnd(_amount!),
              onTap: _setAmount,
            ),
            if (_amount != null)
              Row2(
                leading: IconDisc(CupertinoIcons.xmark, color: tk.danger),
                title: 'Xóa số tiền',
                chevron: false,
                onTap: () => setState(() => _amount = null),
              ),
          ],
        ),
      ],
    );
  }
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({this.initial});
  final int? initial;
  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _c = TextEditingController(
    text: widget.initial == null
        ? ''
        : vnd(widget.initial!).replaceAll(' ₫', ''),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final v = parseMoney(_c.text);
    final err = v > 0 && v < 1000 ? 'Số tiền tối thiểu ${vnd(1000)}' : null;
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        WCard(
          children: [
            Field(
              controller: _c,
              placeholder: 'Số tiền',
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [MoneyFormatter()],
              onChanged: (_) => setState(() {}),
              prefix: Padding(
                padding: const EdgeInsets.only(left: inset),
                child: Text('₫', style: subStyle(tk)),
              ),
            ),
          ],
        ),
        if (err != null) Note(err, color: tk.danger),
        Padding(
          padding: const EdgeInsets.fromLTRB(edge, 20, edge, 0),
          child: PrimaryButton(
            'Xong',
            onPressed: v == 0 || err != null
                ? null
                : () => Navigator.pop(context, v),
          ),
        ),
      ],
    );
  }
}

/// shortcut: deterministic pseudo-QR drawn from the payload, not a scannable QR; swap in a real encoder
/// (EMVCo payload + QR matrix) when the demo must be scanned by a bank app.
class _QrPainter extends CustomPainter {
  _QrPainter(this.payload);
  final String payload;
  static const n = 29;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.width / n;
    final ink = Paint()
      ..color = const Color(0xFF000000)
      ..isAntiAlias = false;
    final paper = Paint()..color = const Color(0xFFFFFFFF);
    final rnd = Random(
      payload.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff),
    );
    bool finder(int x, int y) =>
        (x < 8 && y < 8) || (x >= n - 8 && y < 8) || (x < 8 && y >= n - 8);
    Rect cell(num x, num y, num w) => Rect.fromLTWH(x * m, y * m, w * m, w * m);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!finder(x, y) && rnd.nextBool()) {
          canvas.drawRect(cell(x, y, 1), ink);
        }
      }
    }
    for (final (fx, fy) in const [(0, 0), (n - 7, 0), (0, n - 7)]) {
      canvas
        ..drawRect(cell(fx, fy, 7), ink)
        ..drawRect(cell(fx + 1, fy + 1, 5), paper)
        ..drawRect(cell(fx + 2, fy + 2, 3), ink);
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.payload != payload;
}
