import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../flow.dart';
import '../format.dart';
import '../rules.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'onboarding.dart';
import 'support.dart';

// Area D: Tôi (tab), Hồ sơ và xác thực, Nguồn tiền, Liên kết ngân hàng, Hạn mức, Bảo mật.

(String, Color) _kyc(Tokens tk, KycStatus s) => switch (s) {
  KycStatus.verified => ('Đã xác thực', tk.positive),
  KycStatus.verifying => ('Đang kiểm tra', tk.warn),
  KycStatus.unverified => ('Chưa xác thực', tk.muted),
  KycStatus.idExpiring => ('CCCD sắp hết hạn', tk.warn),
  KycStatus.idExpired => ('CCCD đã hết hạn', tk.danger),
};

const _walletStatus = {
  WalletStatus.active: 'Đang hoạt động',
  WalletStatus.suspended: 'Tạm ngừng',
  WalletStatus.locked: 'Tạm khóa',
};

/// Small tinted pill (KYC status, "Mặc định").
class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
    ),
  );
}

/// Tappable checkbox row used by consent and warning steps.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final on = onChanged != null;
    return Semantics(
      checked: value,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: on ? () => onChanged!(!value) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 12),
          child: Row(
            children: [
              Icon(
                value
                    ? CupertinoIcons.checkmark_square_fill
                    : CupertinoIcons.square,
                size: 26,
                color: on ? tk.accent : tk.line,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: bodyStyle(tk).copyWith(color: on ? tk.fg : tk.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Back button for flow steps that keep their own step history.
Widget backButton(VoidCallback onPressed) =>
    CupertinoNavigationBarBackButton(onPressed: onPressed);

// ── Tôi ─────────────────────────────────────────────
class MeTab extends StatelessWidget {
  const MeTab({super.key});
  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final (kycText, kycColor) = _kyc(tk, store.kyc);
        final src = store.defaultSource;
        return AppPage(
          title: 'Tôi',
          inTab: true,
          children: [
            WCard(
              children: [
                Row2(
                  leading: Avatar(initialsOf(store.name), size: 56),
                  title: store.name,
                  subtitle: store.phone,
                  trailing: _Badge(kycText, kycColor),
                  onTap: () => openProfile(context),
                ),
              ],
            ),
            const SectionHeader('Ví của tôi'),
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.building_2_fill),
                  title: 'Nguồn tiền',
                  subtitle: src == null
                      ? 'Chưa liên kết'
                      : '${store.sources.length} nguồn · mặc định ${src.bankName}',
                  onTap: () => openSources(context),
                ),
                Row2(
                  leading: const IconDisc(CupertinoIcons.gauge),
                  title: 'Hạn mức',
                  subtitle:
                      'Còn ${vnd(generalMonthlyLimit - store.generalUsed(DateTime.now()))} tháng này',
                  onTap: () => openLimits(context),
                ),
                Row2(
                  leading: const IconDisc(CupertinoIcons.lock_fill),
                  title: 'Bảo mật',
                  subtitle: 'Mã PIN, Face ID',
                  onTap: () => openSecurity(context),
                ),
                Row2(
                  leading: const IconDisc(CupertinoIcons.person_crop_rectangle),
                  title: 'Hồ sơ và xác thực',
                  subtitle: kycText,
                  subtitleColor: kycColor,
                  onTap: () => openProfile(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.question_circle),
                  title: 'Trợ giúp',
                  onTap: () => openSupport(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            WCard(
              children: [
                CupertinoButton(
                  minimumSize: const Size(44, 52),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Đăng xuất?',
                      body: 'Lần sau bạn cần nhập số điện thoại, mã OTP và mã PIN để vào ví.',
                      ok: 'Đăng xuất',
                      cancel: 'Hủy',
                      destructive: true,
                    );
                    if (ok) store.signOut();
                  },
                  child: Text(
                    'Đăng xuất',
                    style: TextStyle(fontSize: 17, color: tk.danger),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ── Hồ sơ và xác thực ───────────────────────────────
void openProfile(BuildContext context) => push(context, const _Profile());

class _Profile extends StatelessWidget {
  const _Profile();
  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final (kycText, kycColor) = _kyc(tk, store.kyc);
        final unverified = store.kyc == KycStatus.unverified;
        return AppPage(
          title: 'Hồ sơ và xác thực',
          bottom: unverified
              ? PrimaryButton(
                  'Xác thực ngay',
                  onPressed: () => openOnboarding(context),
                )
              : null,
          children: [
            WCard(
              indent: inset,
              children: [
                DetailRow('Họ và tên', store.name),
                DetailRow('Số điện thoại', store.phone),
                DetailRow('Số ví', store.walletNumber),
              ],
            ),
            const SectionHeader('Giấy tờ tùy thân'),
            WCard(
              indent: inset,
              children: [
                DetailRow('Số CCCD', store.idNumber),
                DetailRow(
                  'Ngày hết hạn',
                  ddmmyyyy(store.idExpiry),
                  valueColor: store.kyc == KycStatus.idExpired
                      ? tk.danger
                      : store.kyc == KycStatus.idExpiring
                      ? tk.warn
                      : null,
                ),
              ],
            ),
            const SectionHeader('Xác thực'),
            WCard(
              indent: inset,
              children: [
                DetailRow('Trạng thái', kycText, valueColor: kycColor),
                DetailRow('Phương thức', unverified ? '—' : kycMethodLabel),
                DetailRow(
                  'Trạng thái ví',
                  _walletStatus[store.walletStatus]!,
                  valueColor: store.walletStatus == WalletStatus.active
                      ? tk.positive
                      : tk.danger,
                ),
              ],
            ),
            if (store.kyc == KycStatus.verifying)
              const Note('Đang kiểm tra giấy tờ, thường xong trong 24 giờ.'),
            if (unverified)
              const Note(
                'Xác thực sinh trắc học để bắt đầu nạp, chuyển và thanh toán.',
              ),
          ],
        );
      },
    );
  }
}

// ── Nguồn tiền ──────────────────────────────────────
void openSources(BuildContext context) => push(context, const _Sources());

class _Sources extends StatelessWidget {
  const _Sources();

  Future<void> _actions(BuildContext context, FundingSource s) async {
    final last = store.sources.length <= 1;
    final pick = await showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: Text('${s.bankName} •••• ${s.last4}'),
        message: last
            ? const Text(
                'Không thể hủy liên kết nguồn tiền duy nhất. Hãy liên kết thêm một nguồn khác trước.',
              )
            : null,
        actions: [
          if (!s.isDefault)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(c, 'default'),
              child: const Text('Đặt làm mặc định'),
            ),
          if (!last)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(c, 'unlink'),
              child: const Text('Hủy liên kết'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c),
          child: const Text('Hủy'),
        ),
      ),
    );
    if (!context.mounted) return;
    if (pick == 'default') store.setDefaultSource(s);
    if (pick == 'unlink') {
      final ok = await authenticate(
        context,
        AuthMethod.pin,
        title: 'Hủy liên kết',
      );
      if (ok != null) store.unlink(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        return AppPage(
          title: 'Nguồn tiền',
          children: [
            if (store.sources.isNotEmpty)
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
                      trailing: s.isDefault
                          ? _Badge('Mặc định', tk.accent)
                          : null,
                      onTap: () => _actions(context, s),
                    ),
                ],
              ),
            if (store.sources.length == 1)
              const Note(
                'Đây là nguồn tiền duy nhất nên không thể hủy liên kết. Liên kết thêm một nguồn khác trước.',
              ),
            if (store.sources.isEmpty)
              const Note(
                'Chưa có nguồn tiền. Liên kết một tài khoản ngân hàng đứng tên bạn để nạp và rút tiền.',
              ),
            const SizedBox(height: 24),
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.plus),
                  title: 'Liên kết ngân hàng',
                  onTap: () => openLinkSource(context),
                ),
              ],
            ),
            const Note(
              'Chỉ liên kết được tài khoản hoặc thẻ ghi nợ nội địa đứng tên bạn.',
            ),
          ],
        );
      },
    );
  }
}

// ── Liên kết ngân hàng ──────────────────────────────
void openLinkSource(BuildContext context) =>
    push(context, const LinkSourceFlow());

const _banks = [
  ('Vietcombank', 'VCB'),
  ('VietinBank', 'VTB'),
  ('BIDV', 'BIDV'),
  ('Techcombank', 'TCB'),
  ('MB Bank', 'MB'),
  ('ACB', 'ACB'),
];

enum _LinkStep { bank, account, consent, bankApp, result }

/// Never gated (rules.md decisions). Also pushed as a replacement by onboarding's ready step.
class LinkSourceFlow extends StatefulWidget {
  const LinkSourceFlow({super.key});
  @override
  State<LinkSourceFlow> createState() => _LinkSourceFlowState();
}

class _LinkSourceFlowState extends State<LinkSourceFlow> {
  var _step = _LinkStep.bank;
  final _history = <_LinkStep>[];
  String _bank = '';
  bool _card = false;
  bool _agree = false;
  bool _handedOff = false;
  bool _linked = false;
  final _number = TextEditingController();

  void _go(_LinkStep s) => setState(() {
    _history.add(_step);
    _step = s;
  });

  void _back() {
    if (_history.isEmpty) {
      Navigator.pop(context);
    } else {
      setState(() => _step = _history.removeLast());
    }
  }

  void _handOff() {
    _go(_LinkStep.bankApp);
    _handedOff = false;
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _handedOff = true);
    });
  }

  void _confirmInBank() {
    // Mock lookup: an account number ending in 1111 belongs to someone else.
    _linked = !_number.text.endsWith('1111');
    if (_linked) store.link(_bank, _number.text, isCard: _card);
    setState(() {
      _history.clear(); // result is final: no way back into the hand-off
      _step = _LinkStep.result;
    });
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final back = _step == _LinkStep.result
        ? const SizedBox()
        : backButton(_back);
    switch (_step) {
      case _LinkStep.bank:
        return AppPage(
          title: 'Liên kết ngân hàng',
          large: false,
          leading: back,
          children: [
            const SectionHeader('Chọn ngân hàng'),
            WCard(
              children: [
                for (final (name, mono) in _banks)
                  Row2(
                    leading: _Monogram(mono),
                    title: name,
                    onTap: () {
                      _bank = name;
                      _go(_LinkStep.account);
                    },
                  ),
              ],
            ),
          ],
        );
      case _LinkStep.account:
        final n = _number.text.length;
        final valid = n >= 6 && n <= 19;
        return AppPage(
          title: _bank,
          large: false,
          leading: back,
          bottom: PrimaryButton(
            'Tiếp tục',
            onPressed: valid ? () => _go(_LinkStep.consent) : null,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: edge),
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: _card,
                onValueChanged: (v) => setState(() => _card = v ?? false),
                children: const {
                  false: Text('Tài khoản'),
                  true: Text('Thẻ ghi nợ'),
                },
              ),
            ),
            SectionHeader(_card ? 'Số thẻ' : 'Số tài khoản'),
            WCard(
              children: [
                Field(
                  controller: _number,
                  autofocus: true,
                  placeholder: '6–19 chữ số',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(19),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            if (n > 0 && n < 6)
              Note(
                'Số ${_card ? 'thẻ' : 'tài khoản'} cần ít nhất 6 chữ số',
                color: tk.danger,
              )
            else
              Note(
                '${_card ? 'Thẻ' : 'Tài khoản'} phải đứng tên ${store.name.toUpperCase()}.',
              ),
          ],
        );
      case _LinkStep.consent:
        return AppPage(
          title: 'Đồng ý chia sẻ',
          large: false,
          leading: back,
          bottom: PrimaryButton(
            'Tiếp tục',
            onPressed: _agree ? _handOff : null,
          ),
          children: [
            const SectionHeader('Ví gửi cho ngân hàng'),
            WCard(
              indent: inset,
              children: [
                DetailRow('Họ và tên', store.name),
                DetailRow('Số CCCD', store.idNumber),
                DetailRow('Số điện thoại', store.phone),
              ],
            ),
            const SectionHeader('Ngân hàng gửi cho ví'),
            WCard(
              indent: inset,
              children: [
                const DetailRow('Tên chủ tài khoản', 'Để đối chiếu'),
                DetailRow(
                  _card ? 'Số thẻ' : 'Số tài khoản',
                  '•••• ${_number.text.substring(_number.text.length - 4)}',
                ),
              ],
            ),
            Note(
              'Tên chủ ${_card ? 'thẻ' : 'tài khoản'} phải trùng với chủ ví (${store.name}). '
              'Ví chỉ dùng nguồn tiền này để nạp và rút theo yêu cầu của bạn.',
            ),
            const SizedBox(height: 16),
            WCard(
              children: [
                CheckRow(
                  label: 'Tôi đồng ý chia sẻ thông tin trên với $_bank',
                  value: _agree,
                  onChanged: (v) => setState(() => _agree = v),
                ),
              ],
            ),
          ],
        );
      case _LinkStep.bankApp:
        return AppPage(
          title: _bank,
          large: false,
          leading: back,
          bottom: _handedOff
              ? PrimaryButton('Xác nhận liên kết', onPressed: _confirmInBank)
              : null,
          children: [
            const SizedBox(height: 48),
            Center(
              child: _Monogram(
                _banks.firstWhere((b) => b.$1 == _bank).$2,
                size: 72,
              ),
            ),
            const SizedBox(height: 20),
            if (!_handedOff) ...[
              const CupertinoActivityIndicator(radius: 14),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'Đang chuyển sang ứng dụng $_bank…',
                  style: bodyStyle(tk),
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: edge + inset),
                child: Text(
                  'Ứng dụng $_bank đề nghị liên kết ${_card ? 'thẻ' : 'tài khoản'} •••• '
                  '${_number.text.substring(_number.text.length - 4)} với ví của ${store.name}.',
                  textAlign: TextAlign.center,
                  style: bodyStyle(tk),
                ),
              ),
          ],
        );
      case _LinkStep.result:
        return AppPage(
          title: '',
          large: false,
          leading: back,
          bottom: Column(
            children: [
              PrimaryButton('Xong', onPressed: () => Navigator.pop(context)),
              if (!_linked) ...[
                const SizedBox(height: 8),
                CupertinoButton(
                  onPressed: () => setState(() {
                    _number.clear();
                    _agree = false;
                    _history.add(_LinkStep.bank);
                    _step = _LinkStep.account;
                  }),
                  child: const Text('Thử tài khoản khác'),
                ),
              ],
            ],
          ),
          children: [
            const SizedBox(height: 24),
            Center(
              child: IconDisc(
                _linked ? CupertinoIcons.checkmark_alt : CupertinoIcons.xmark,
                color: _linked ? tk.positive : tk.danger,
                size: 88,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                _linked ? 'Đã liên kết $_bank' : 'Tài khoản không đứng tên bạn',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: tk.fg,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(edge + 8, 8, edge + 8, 0),
              child: Text(
                _linked
                    ? '${_card ? 'Thẻ ghi nợ' : 'Tài khoản'} •••• ${_number.text.substring(_number.text.length - 4)} đã sẵn sàng để nạp và rút tiền.'
                    : 'Tên chủ ${_card ? 'thẻ' : 'tài khoản'} tại $_bank khác với tên chủ ví. Chỉ liên kết được nguồn tiền đứng tên ${store.name}.',
                textAlign: TextAlign.center,
                style: subStyle(tk),
              ),
            ),
          ],
        );
    }
  }
}

/// Neutral bank monogram (no logos).
class _Monogram extends StatelessWidget {
  const _Monogram(this.text, {this.size = 40});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tk.line, shape: BoxShape.circle),
        child: Text(
          text,
          style: TextStyle(
            fontSize: size * (text.length > 3 ? .26 : .3),
            fontWeight: FontWeight.w700,
            color: tk.muted,
          ),
        ),
      ),
    );
  }
}

// ── Hạn mức ─────────────────────────────────────────
void openLimits(BuildContext context) => push(context, const _Limits());

class _Meter extends StatelessWidget {
  const _Meter({
    required this.title,
    required this.used,
    required this.limit,
    required this.note,
  });
  final String title, note;
  final int used, limit;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final left = (limit - used).clamp(0, limit);
    final f = (used / limit).clamp(0.0, 1.0);
    return Pad(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: titleStyle(tk))),
              Text(
                '${vnd(limit)}/tháng',
                style: subStyle(tk).copyWith(fontFeatures: tabular),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: '$title: đã dùng ${vnd(used)}, còn lại ${vnd(left)}',
            excludeSemantics: true,
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: tk.line,
                borderRadius: BorderRadius.circular(4),
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: f,
                child: Container(
                  decoration: BoxDecoration(
                    color: f > .9 ? tk.warn : tk.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Đã dùng ${vnd(used)}',
                  style: subStyle(tk).copyWith(fontFeatures: tabular),
                ),
              ),
              Text(
                'Còn lại ${vnd(left)}',
                style: subStyle(tk).copyWith(
                  color: tk.fg,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(note, style: subStyle(tk).copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _Explain extends StatelessWidget {
  const _Explain(this.title, this.body);
  final String title, body;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Pad(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: titleStyle(tk)),
          const SizedBox(height: 4),
          Text(body, style: subStyle(tk)),
        ],
      ),
    );
  }
}

class _Limits extends StatelessWidget {
  const _Limits();
  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final now = DateTime.now();
        final day = store.dayCounter(now);
        final slots = store.freeSlotsLeft(now);
        return AppPage(
          title: 'Hạn mức',
          children: [
            const SectionHeader('Tháng này'),
            WCard(
              indent: inset,
              children: [
                _Meter(
                  title: 'Hạn mức chung',
                  used: store.generalUsed(now),
                  limit: generalMonthlyLimit,
                  note: 'Tính trên chuyển tiền, thanh toán và hóa đơn không thiết yếu. Nạp tiền, rút tiền và tiền nhận vào không tính.',
                ),
                _Meter(
                  title: 'Hạn mức thiết yếu',
                  used: store.essentialUsed(now),
                  limit: essentialMonthlyLimit,
                  note: 'Riêng cho hóa đơn điện, không trừ vào hạn mức chung.',
                ),
              ],
            ),
            Note(
              'Làm mới vào ngày 1 hàng tháng. Giao dịch không thành công không bị tính.',
            ),
            const SectionHeader('Hôm nay'),
            WCard(
              indent: inset,
              children: [
                _Meter(
                  title: 'Xác thực bằng mã PIN',
                  used: day,
                  limit: pinMaxPerDay,
                  note:
                      'Tổng nạp, rút và chuyển tiền đã xác thực bằng mã PIN hoặc Face ID hôm nay. '
                      'Khi vượt ${vnd(pinMaxPerDay)}, giao dịch tiếp theo cần xác thực khuôn mặt. '
                      'Bộ đếm về 0 sau mỗi lần xác thực khuôn mặt và lúc 0 giờ.',
                ),
              ],
            ),
            const SectionHeader('Mỗi giao dịch'),
            WCard(
              indent: inset,
              children: [
                _Explain(
                  'Nạp, rút và chuyển tiền',
                  'Dùng mã PIN hoặc Face ID cho giao dịch đến ${vnd(pinMaxPerTx)} mỗi lần và tổng ${vnd(pinMaxPerDay)} mỗi ngày. '
                      'Cao hơn mức này cần xác thực khuôn mặt.',
                ),
                _Explain(
                  'Thanh toán và hóa đơn',
                  'Dùng mã PIN hoặc Face ID cho giao dịch đến ${vnd(merchantFaceThreshold)} mỗi lần. '
                      'Cao hơn mức này cần xác thực khuôn mặt.',
                ),
                _Explain(
                  'Chuyển đến ngân hàng',
                  'Tối đa ${vnd(bankMaxPerTx)} mỗi giao dịch.',
                ),
              ],
            ),
            const SectionHeader('Phí'),
            WCard(
              indent: inset,
              children: [
                DetailRow(
                  'Lượt miễn phí còn lại',
                  '$slots/$freeSlotsPerMonth',
                  strong: true,
                ),
              ],
            ),
            const Note(
              'Rút tiền và chuyển đến ngân hàng dùng chung $freeSlotsPerMonth lượt miễn phí mỗi tháng. '
              'Hết lượt, phí 0,5% mỗi giao dịch, tối thiểu 1.000 ₫. Nạp tiền, chuyển đến ví, thanh toán và hóa đơn miễn phí.',
            ),
          ],
        );
      },
    );
  }
}

// ── Bảo mật ─────────────────────────────────────────
void openSecurity(BuildContext context) => push(context, const _Security());

class _Security extends StatelessWidget {
  const _Security();
  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        return AppPage(
          title: 'Bảo mật',
          children: [
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.lock_fill),
                  title: 'Đổi mã PIN',
                  onTap: () => push(context, const _ChangePin()),
                ),
                Row2(
                  leading: const IconDisc(CupertinoIcons.viewfinder),
                  title: 'Face ID',
                  subtitle: 'Thay mã PIN khi xác thực giao dịch',
                  trailing: CupertinoSwitch(
                    value: store.deviceBiometric,
                    onChanged: (on) async {
                      if (!on) return store.setDeviceBiometric(false);
                      // Turning it on is a security change: confirm with PIN first.
                      final ok = await authenticate(
                        context,
                        AuthMethod.pin,
                        title: 'Bật Face ID',
                      );
                      if (ok != null) store.setDeviceBiometric(true);
                    },
                  ),
                ),
              ],
            ),
            Note(
              'Face ID chỉ thay mã PIN với giao dịch đến ${vnd(pinMaxPerTx)}. '
              'Giao dịch lớn hơn vẫn cần xác thực khuôn mặt. Ví không bao giờ ghi nhớ mã PIN.',
            ),
          ],
        );
      },
    );
  }
}

/// New PIN then confirm; reused by onboarding. Calls [onDone] with the confirmed PIN.
class PinCreator extends StatefulWidget {
  const PinCreator({super.key, required this.onDone});
  final ValueChanged<String> onDone;
  @override
  State<PinCreator> createState() => _PinCreatorState();
}

class _PinCreatorState extends State<PinCreator> {
  String? _first;
  String? _error;
  int _round = 0; // new key per stage resets the pad

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Column(
      children: [
        const SizedBox(height: 24),
        Text(
          _first == null ? 'Tạo mã PIN mới' : 'Nhập lại mã PIN mới',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: tk.fg,
          ),
        ),
        const SizedBox(height: 6),
        Text('6 số, dùng để xác thực giao dịch', style: subStyle(tk)),
        const SizedBox(height: 24),
        PinPad(
          key: ValueKey(_round),
          message: _error,
          messageColor: tk.danger,
          onComplete: (p) {
            if (_first == null) {
              setState(() {
                _first = p;
                _error = null;
                _round++;
              });
            } else if (p == _first) {
              widget.onDone(p);
            } else {
              setState(() {
                _first = null;
                _error = 'Mã PIN nhập lại không khớp. Tạo lại mã PIN mới';
                _round++;
              });
            }
            return true;
          },
        ),
      ],
    );
  }
}

class _ChangePin extends StatefulWidget {
  const _ChangePin();
  @override
  State<_ChangePin> createState() => _ChangePinState();
}

class _ChangePinState extends State<_ChangePin> {
  bool _current = true;
  bool _wrong = false;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return AppPage(
      title: 'Đổi mã PIN',
      large: false,
      children: [
        if (_current) ...[
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Nhập mã PIN hiện tại',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: tk.fg,
              ),
            ),
          ),
          const SizedBox(height: 30),
          // shortcut: no 5-attempt lock here (the lock lives privately in flow.dart's PIN sheet); share it if this ships.
          PinPad(
            message: _wrong ? 'Mã PIN không đúng' : null,
            messageColor: tk.danger,
            onComplete: (p) {
              // Same rule as flow.dart: a wallet without a stored PIN accepts any 6 digits.
              if (store.pin.isEmpty || p == store.pin) {
                setState(() => _current = false);
                return true;
              }
              setState(() => _wrong = true);
              return false;
            },
          ),
        ] else
          PinCreator(
            onDone: (p) async {
              store.setPin(p);
              unawaited(HapticFeedback.mediumImpact());
              await confirmDialog(
                context,
                title: 'Đã đổi mã PIN',
                body: 'Dùng mã PIN mới cho các giao dịch tiếp theo.',
              );
              if (context.mounted) Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
