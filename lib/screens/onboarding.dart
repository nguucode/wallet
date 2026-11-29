import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../flow.dart';
import '../format.dart';
import '../rules.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'me.dart';

// Area D: Mở ví (outside the shell). Shown as the app root while store.signedIn is false.
// Order from rules.md#onboarding: phone → OTP → PIN → id method → (capture → NFC | VNeID) → face
// → verifying → warning → terms → ready.

/// How the customer verified, shown on Hồ sơ và xác thực.
/// shortcut: lives here because Store has no kycMethod field; move to Store when it gets one.
String kycMethodLabel = 'CCCD gắn chip';

const _personaPhone = '0901 234 567';

enum _Step {
  phone,
  otp,
  pin,
  idMethod,
  idCapture,
  nfc,
  vneid,
  face,
  verifying,
  warning,
  terms,
  ready,
}

class OnboardingFlow extends StatefulWidget {
  /// [verifyOnly]: opened from gate #1 by a signed-in, unverified wallet; starts at id-method.
  const OnboardingFlow({super.key, this.verifyOnly = false});
  final bool verifyOnly;
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

void openOnboarding(BuildContext context) =>
    push(context, const OnboardingFlow(verifyOnly: true));

class _OnboardingFlowState extends State<OnboardingFlow> {
  late var _step = widget.verifyOnly ? _Step.idMethod : _Step.phone;
  final _history = <_Step>[];
  final _phone = TextEditingController();
  bool _returning =
      false; // persona's number: sign back in instead of opening a wallet
  bool _nfc = true;
  bool _pinWrong = false;

  void _go(_Step s) => setState(() {
    _history.add(_step);
    _step = s;
  });

  void _back() {
    if (_history.isEmpty) {
      Navigator.maybePop(context);
    } else {
      setState(() => _step = _history.removeLast());
    }
  }

  void _submitPhone() {
    _returning = _phone.text == _personaPhone;
    if (!_returning) store.startNewWallet(_phone.text);
    _go(_Step.otp);
  }

  void _finish({required bool link}) {
    store.completeOnboarding(phoneNumber: store.phone, needsReview: false);
    final nav = Navigator.of(context, rootNavigator: true);
    if (widget.verifyOnly) {
      // Pushed over the shell: replace this flow, or just close it.
      link
          ? nav.pushReplacement(
              CupertinoPageRoute(builder: (_) => const LinkSourceFlow()),
            )
          : nav.pop();
    } else if (link) {
      // App root: the shell replaces this flow on the next frame; the link flow sits above it.
      openLinkSource(context);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final canBack = _history.isNotEmpty || widget.verifyOnly;
    final back = canBack ? backButton(_back) : const SizedBox();
    switch (_step) {
      case _Step.phone:
        final ok = RegExp(r'^0\d{3} \d{3} \d{3}$').hasMatch(_phone.text);
        return AppPage(
          title: 'Mở ví',
          large: false,
          leading: back,
          bottom: PrimaryButton(
            'Tiếp tục',
            onPressed: ok ? _submitPhone : null,
          ),
          children: [
            _Heading(
              'Nhập số điện thoại',
              'Số điện thoại cũng là số ví của bạn.',
            ),
            WCard(
              children: [
                Field(
                  controller: _phone,
                  autofocus: true,
                  placeholder: '0901 234 567',
                  keyboardType: TextInputType.phone,
                  inputFormatters: [_PhoneFormatter()],
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            const Note('Đã có ví? Nhập số đã đăng ký để đăng nhập lại.'),
          ],
        );
      case _Step.otp:
        return _OtpStep(
          phone: _phone.text,
          leading: back,
          onDone: () => _go(_Step.pin),
        );
      case _Step.pin:
        if (_returning) {
          return AppPage(
            title: 'Đăng nhập',
            large: false,
            leading: back,
            children: [
              _Heading('Nhập mã PIN', 'Mã PIN 6 số của ví $_personaPhone'),
              PinPad(
                message: _pinWrong ? 'Mã PIN không đúng' : null,
                messageColor: tk.danger,
                onComplete: (p) {
                  // Same rule as flow.dart: a wallet without a stored PIN accepts any 6 digits.
                  if (store.pin.isNotEmpty && p != store.pin) {
                    setState(() => _pinWrong = true);
                    return false;
                  }
                  store.resetPersona();
                  return true;
                },
              ),
            ],
          );
        }
        return AppPage(
          title: 'Mã PIN',
          large: false,
          leading: back,
          children: [
            PinCreator(
              onDone: (p) {
                store.setPin(p);
                _go(_Step.idMethod);
              },
            ),
          ],
        );
      case _Step.idMethod:
        void pick(bool nfc) {
          _nfc = nfc;
          kycMethodLabel = nfc ? 'CCCD gắn chip' : 'VNeID';
          _go(nfc ? _Step.idCapture : _Step.vneid);
        }
        return AppPage(
          title: 'Xác thực',
          large: false,
          leading: back,
          children: [
            _Heading(
              'Chọn cách xác thực',
              'Theo quy định, ví cần xác thực bằng giấy tờ gắn chip trước khi giao dịch.',
            ),
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.creditcard),
                  title: 'CCCD gắn chip qua NFC',
                  subtitle: 'Chụp CCCD rồi áp thẻ vào mặt sau điện thoại',
                  onTap: () => pick(true),
                ),
                Row2(
                  leading: const IconDisc(CupertinoIcons.checkmark_shield),
                  title: 'VNeID',
                  subtitle: 'Chia sẻ thông tin từ ứng dụng VNeID mức 2',
                  onTap: () => pick(false),
                ),
              ],
            ),
          ],
        );
      case _Step.idCapture:
        return _CaptureStep(leading: back, onDone: () => _go(_Step.nfc));
      case _Step.nfc:
        return _BusyStep(
          key: const ValueKey('nfc'),
          title: 'Đọc chip CCCD',
          leading: back,
          icon: CupertinoIcons.dot_radiowaves_right,
          idle: 'Tháo ốp lưng, đặt CCCD vào mặt sau điện thoại và giữ yên.',
          busy: 'Đang đọc chip… giữ yên thẻ',
          button: 'Bắt đầu đọc',
          progress: true,
          onDone: () => _go(_Step.face),
        );
      case _Step.vneid:
        return AppPage(
          title: 'VNeID',
          large: false,
          leading: back,
          bottom: PrimaryButton(
            'Đồng ý chia sẻ',
            onPressed: () => _go(_Step.face),
          ),
          children: [
            _Heading(
              'Thông tin từ VNeID',
              'Ví nhận các thông tin sau để mở ví đứng tên bạn.',
            ),
            WCard(
              indent: inset,
              children: [
                DetailRow('Họ và tên', store.name),
                DetailRow('Số CCCD', store.idNumber),
                const DetailRow('Ngày sinh', '14/06/1994'),
                DetailRow('Ngày hết hạn', ddmmyyyy(store.idExpiry)),
                const DetailRow('Nơi thường trú', 'Phường Ba Đình, Hà Nội'),
              ],
            ),
            const Note(
              'Thông tin được VNeID xác nhận, bạn không cần chụp CCCD.',
            ),
          ],
        );
      case _Step.face:
        return _BusyStep(
          key: const ValueKey('face'),
          title: 'Xác thực khuôn mặt',
          leading: back,
          icon: CupertinoIcons.person_crop_circle,
          idle: 'Đưa khuôn mặt vào khung tròn, giữ máy ngang tầm mắt, nơi đủ sáng.',
          busy: _nfc
              ? 'Đang so khớp với ảnh trong chip CCCD…'
              : 'Đang so khớp với ảnh từ VNeID…',
          button: 'Bắt đầu',
          onDone: () => _go(_Step.verifying),
        );
      case _Step.verifying:
        return _BusyStep(
          key: const ValueKey('verifying'),
          title: 'Đang xác thực',
          leading: const SizedBox(),
          icon: CupertinoIcons.checkmark_shield,
          idle: '',
          busy: 'Đang kiểm tra thông tin của bạn…',
          autoStart: true,
          duration: const Duration(seconds: 2),
          onDone: () => setState(() {
            _history.clear(); // identity is verified: no way back into capture or scan
            _step = _Step.warning;
          }),
        );
      case _Step.warning:
        return _WarningStep(onDone: () => _go(_Step.terms));
      case _Step.terms:
        return AppPage(
          title: 'Điều khoản',
          large: false,
          leading: back,
          bottom: PrimaryButton(
            'Đồng ý và tiếp tục',
            onPressed: () => _go(_Step.ready),
          ),
          children: [
            _Heading(
              'Điều khoản sử dụng ví',
              'Đọc các điểm chính trước khi đồng ý.',
            ),
            WCard(
              indent: inset,
              children: const [
                _Para(
                  'Ví là ví điện tử đứng tên bạn. Số dư không được trả lãi và không phải tiền gửi ngân hàng.',
                ),
                _Para(
                  'Bạn chỉ nạp và rút tiền qua tài khoản hoặc thẻ ghi nợ đứng tên bạn.',
                ),
                _Para(
                  'Bạn tự bảo mật mã PIN và điện thoại. Ví không bao giờ hỏi mã PIN hay mã OTP qua điện thoại.',
                ),
                _Para(
                  'Giao dịch đã thành công không thể hủy. Yêu cầu hỗ trợ được mở trong 60 ngày.',
                ),
              ],
            ),
            const Note(
              'Bấm "Đồng ý và tiếp tục" nghĩa là bạn chấp nhận Điều khoản sử dụng và Chính sách bảo vệ dữ liệu cá nhân.',
            ),
          ],
        );
      case _Step.ready:
        return AppPage(
          title: '',
          large: false,
          leading: const SizedBox(),
          bottom: Column(
            children: [
              PrimaryButton(
                'Liên kết ngân hàng',
                onPressed: () => _finish(link: true),
              ),
              const SizedBox(height: 8),
              SecondaryButton('Để sau', onPressed: () => _finish(link: false)),
            ],
          ),
          children: [
            const SizedBox(height: 24),
            Center(
              child: IconDisc(
                CupertinoIcons.checkmark_alt,
                color: tk.positive,
                size: 88,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'Ví đã sẵn sàng',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: tk.fg,
                ),
              ),
            ),
            const SizedBox(height: 24),
            WCard(
              indent: inset,
              children: [
                DetailRow('Số ví', store.walletNumber, strong: true),
                DetailRow('Hạn mức chung', '${vnd(generalMonthlyLimit)}/tháng'),
                DetailRow(
                  'Hạn mức thiết yếu',
                  '${vnd(essentialMonthlyLimit)}/tháng',
                ),
              ],
            ),
            const Note(
              'Liên kết một tài khoản ngân hàng đứng tên bạn để nạp tiền và bắt đầu giao dịch.',
            ),
          ],
        );
    }
  }
}

/// "0901234567" → "0901 234 567" while typing; digits only, max 10.
class _PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 10) return oldValue;
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 4 || i == 7) b.write(' ');
      b.write(d[i]);
    }
    final text = b.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.sub);
  final String title, sub;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(edge + 4, 16, edge + 4, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: tk.fg,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(sub, style: subStyle(tk)),
        ],
      ),
    );
  }
}

class _Para extends StatelessWidget {
  const _Para(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Pad(child: Text(text, style: bodyStyle(Tokens.of(context))));
}

class _OtpStep extends StatefulWidget {
  const _OtpStep({
    required this.phone,
    required this.leading,
    required this.onDone,
  });
  final String phone;
  final Widget leading;
  final VoidCallback onDone;
  @override
  State<_OtpStep> createState() => _OtpStepState();
}

class _OtpStepState extends State<_OtpStep> {
  final _code = TextEditingController();
  Timer? _timer;
  int _left = 60;

  void _start() {
    _timer?.cancel();
    setState(() => _left = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) t.cancel();
      setState(() => _left--);
    });
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final ok = _code.text.length == 6;
    return AppPage(
      title: 'Mã OTP',
      large: false,
      leading: widget.leading,
      bottom: PrimaryButton('Tiếp tục', onPressed: ok ? widget.onDone : null),
      children: [
        _Heading('Nhập mã OTP', 'Mã 6 số đã gửi qua SMS đến ${widget.phone}'),
        WCard(
          children: [
            // shortcut: any 6 digits pass (no SMS backend); verify server-side when there is one.
            Field(
              controller: _code,
              autofocus: true,
              placeholder: '6 chữ số',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (v) {
                setState(() {});
                if (v.length == 6) widget.onDone();
              },
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: edge + inset - 4, top: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _left > 0
                ? Padding(
                    padding: const EdgeInsets.only(left: 4, top: 8),
                    child: Text(
                      'Gửi lại mã sau $_left giây',
                      style: subStyle(tk).copyWith(fontFeatures: tabular),
                    ),
                  )
                : CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(44, 44),
                    onPressed: _start,
                    child: const Text(
                      'Gửi lại mã',
                      style: TextStyle(fontSize: 15),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _CaptureStep extends StatefulWidget {
  const _CaptureStep({required this.leading, required this.onDone});
  final Widget leading;
  final VoidCallback onDone;
  @override
  State<_CaptureStep> createState() => _CaptureStepState();
}

class _CaptureStepState extends State<_CaptureStep> {
  final _done = <bool>[false, false];
  int? _busy;

  Future<void> _shoot(int i) async {
    setState(() => _busy = i);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      setState(() {
        _done[i] = true;
        _busy = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    Widget side(int i, String label) => Row2(
      leading: IconDisc(
        _done[i] ? CupertinoIcons.checkmark_alt : CupertinoIcons.camera,
        color: _done[i] ? tk.positive : null,
      ),
      title: label,
      subtitle: _busy == i
          ? 'Đang chụp…'
          : _done[i]
          ? 'Đã chụp, ảnh rõ nét'
          : 'Chạm để chụp',
      subtitleColor: _done[i] ? tk.positive : null,
      chevron: false,
      trailing: _busy == i ? const CupertinoActivityIndicator() : null,
      onTap: _busy == null ? () => _shoot(i) : null,
    );
    return AppPage(
      title: 'Chụp CCCD',
      large: false,
      leading: widget.leading,
      bottom: PrimaryButton(
        'Tiếp tục',
        onPressed: _done.every((d) => d) ? widget.onDone : null,
      ),
      children: [
        _Heading(
          'Chụp hai mặt CCCD',
          'Đặt thẻ trên nền phẳng, đủ sáng, không bị lóa.',
        ),
        WCard(children: [side(0, 'Mặt trước'), side(1, 'Mặt sau')]),
      ],
    );
  }
}

/// A mock scan: idle text + button, then a busy state for [duration], then [onDone].
class _BusyStep extends StatefulWidget {
  const _BusyStep({
    super.key,
    required this.title,
    required this.leading,
    required this.icon,
    required this.idle,
    required this.busy,
    required this.onDone,
    this.button = '',
    this.autoStart = false,
    this.progress = false,
    this.duration = const Duration(milliseconds: 2400),
  });
  final String title, idle, busy, button;
  final Widget leading;
  final IconData icon;
  final VoidCallback onDone;
  final bool autoStart, progress;
  final Duration duration;
  @override
  State<_BusyStep> createState() => _BusyStepState();
}

class _BusyStepState extends State<_BusyStep> {
  bool _running = false;
  Timer? _timer;

  void _start() {
    setState(() => _running = true);
    _timer = Timer(widget.duration, () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return AppPage(
      title: widget.title,
      large: false,
      leading: widget.leading,
      bottom: widget.autoStart
          ? null
          : PrimaryButton(widget.button, onPressed: _running ? null : _start),
      children: [
        const SizedBox(height: 40),
        Center(
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tk.card,
              border: Border.all(
                color: _running ? tk.accent : tk.line,
                width: 4,
              ),
            ),
            child: _running && !widget.progress
                ? const CupertinoActivityIndicator(radius: 18)
                : Icon(
                    widget.icon,
                    size: 88,
                    color: _running ? tk.accent : tk.muted,
                  ),
          ),
        ),
        const SizedBox(height: 24),
        if (widget.progress && _running)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              edge + inset,
              0,
              edge + inset,
              16,
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: widget.duration,
              builder: (_, v, _) => Semantics(
                label: 'Đã đọc ${(v * 100).round()}%',
                excludeSemantics: true,
                child: Container(
                  height: 8,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: tk.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      decoration: BoxDecoration(
                        color: tk.accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: edge + inset),
          child: Text(
            _running ? widget.busy : widget.idle,
            textAlign: TextAlign.center,
            style: bodyStyle(tk),
          ),
        ),
      ],
    );
  }
}

const _prohibited = [
  'Cho thuê, cho mượn, mua bán ví hoặc thông tin mở ví.',
  'Mở ví hộ người khác hoặc dùng giấy tờ của người khác.',
  'Dùng ví cho giao dịch cờ bạc, lừa đảo, rửa tiền, tài trợ khủng bố hoặc giao dịch bất hợp pháp khác.',
  'Dùng ví để rút tiền mặt hộ, chuyển tiền hộ hoặc nhận tiền thay cho người khác có thu phí.',
  'Cung cấp mã PIN, mã OTP hoặc cho người khác dùng điện thoại đã cài ví.',
  'Can thiệp, làm sai lệch dữ liệu hoặc hệ thống của ví.',
];

class _WarningStep extends StatefulWidget {
  const _WarningStep({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_WarningStep> createState() => _WarningStepState();
}

class _WarningStepState extends State<_WarningStep> {
  bool _end = false, _read = false;

  bool _onScroll(ScrollMetrics m) {
    if (!_end && m.extentAfter < 8) setState(() => _end = true);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    // ScrollMetricsNotification also covers a list short enough to need no scrolling.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onScroll(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _onScroll(n.metrics),
        child: AppPage(
          title: 'Cảnh báo',
          large: false,
          leading: const SizedBox(),
          bottom: PrimaryButton(
            'Tiếp tục',
            onPressed: _end && _read ? widget.onDone : null,
          ),
          children: [
            _Heading(
              'Hành vi bị cấm khi dùng ví',
              'Theo quy định của Ngân hàng Nhà nước, các hành vi sau bị nghiêm cấm.',
            ),
            WCard(
              indent: inset + 28,
              children: [
                for (final (i, t) in _prohibited.indexed)
                  Padding(
                    padding: const EdgeInsets.all(inset),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text('${i + 1}.', style: titleStyle(tk)),
                        ),
                        Expanded(child: Text(t, style: bodyStyle(tk))),
                      ],
                    ),
                  ),
              ],
            ),
            const Note(
              'Vi phạm có thể dẫn đến tạm khóa hoặc đóng ví và bị xử lý theo pháp luật.',
            ),
            const SizedBox(height: 16),
            WCard(
              children: [
                CheckRow(
                  label: 'Tôi đã đọc và hiểu',
                  value: _read,
                  onChanged: (v) => setState(() => _read = v),
                ),
              ],
            ),
            if (!_end) const Note('Cuộn xuống hết danh sách để tiếp tục.'),
          ],
        ),
      ),
    );
  }
}
