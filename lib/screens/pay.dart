import 'dart:async';
import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../flow.dart';
import '../format.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'transfer.dart';

// Area B: Quét mã, Thanh toán (merchant), Mã thanh toán.
void openScan(BuildContext context) => push(context, const _ScanPage());
void openPayMerchant(BuildContext context, Merchant merchant) =>
    push(context, _merchantPage(merchant));
void openPaymentCode(BuildContext context) =>
    unawaited(_openPaymentCode(context));

// ── Thanh toán ──────────────────────────────────────

Widget _merchantPage(Merchant m) => AmountStep(
  title: 'Thanh toán',
  type: TxType.qrMerchant,
  initialAmount: m.fixedAmount,
  fixedAmount: m.fixedAmount != null,
  header: WCard(
    children: [
      Row2(
        leading: const IconDisc(CupertinoIcons.bag_fill),
        title: m.name,
        subtitle: m.category,
      ),
    ],
  ),
  onNext: (c, amount, _, _) => push(
    c,
    ConfirmPage(
      Draft(
        type: TxType.qrMerchant,
        amount: amount,
        counterparty: m.name,
        counterpartyDetail: m.category,
      ),
    ),
  ),
);

// ── Quét mã ─────────────────────────────────────────

class _ScanPage extends StatefulWidget {
  const _ScanPage();
  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage>
    with SingleTickerProviderStateMixin {
  late final _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  bool _torch = false;
  bool _unknown = false;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // shortcut: sample codes stand in for a camera (simulator and web have none); wire a scanner package for a real build.
    final cafe = store.merchants.firstWhere((m) => m.name == 'Cà phê Phố Cổ');
    final market = store.merchants.firstWhere(
      (m) => m.name == 'Siêu thị Hoa Sen',
    );
    final ha = store.contacts.firstWhere((c) => c.name == 'Lê Thu Hà');
    final house = store.bankRecipients.firstWhere((r) => r.id == 'R3');
    final nav = Navigator.of(context, rootNavigator: true);
    final samples = [
      (
        CupertinoIcons.bag_fill,
        cafe.name,
        'Cửa hàng · ${vnd(cafe.fixedAmount!)}',
        () => nav.pushReplacement(
          CupertinoPageRoute<void>(builder: (_) => _merchantPage(cafe)),
        ),
      ),
      (
        CupertinoIcons.bag_fill,
        market.name,
        'Cửa hàng · tự nhập số tiền',
        () => nav.pushReplacement(
          CupertinoPageRoute<void>(builder: (_) => _merchantPage(market)),
        ),
      ),
      (
        CupertinoIcons.person_fill,
        ha.name,
        'Mã nhận tiền · Ví',
        () => openTransferWallet(context, contact: ha),
      ),
      (
        CupertinoIcons.building_2_fill,
        house.holderName,
        'VietQR · ${house.bankName} · ${vnd(6500000)}',
        () => openTransferBank(
          context,
          recipient: house,
          amount: 6500000,
          message: 'Tien nha',
        ),
      ),
      (
        CupertinoIcons.question,
        'Mã không xác định',
        'Không phải mã thanh toán',
        () => setState(() => _unknown = true),
      ),
    ];
    final top = MediaQuery.paddingOf(context).top;
    // The camera is always dark, whatever the system appearance.
    return CupertinoTheme(
      data: CupertinoTheme.of(context).copyWith(brightness: Brightness.dark),
      child: Builder(
        builder: (context) {
          final tk = Tokens.of(context);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: CupertinoPageScaffold(
              backgroundColor: const Color(0xFF000000),
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Center(
                            child: SizedBox.square(
                              dimension: 230,
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _Corners(
                                        _unknown ? tk.danger : tk.fg,
                                      ),
                                    ),
                                  ),
                                  if (!_unknown)
                                    Positioned.fill(
                                      left: 16,
                                      right: 16,
                                      top: 12,
                                      bottom: 12,
                                      child: AnimatedBuilder(
                                        animation: _line,
                                        builder: (_, _) => Align(
                                          alignment: Alignment(
                                            0,
                                            _line.value * 2 - 1,
                                          ),
                                          child: Container(
                                            height: 2,
                                            color: tk.accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: top + 4,
                          left: 8,
                          right: 8,
                          child: Row(
                            children: [
                              _RoundButton(
                                icon: CupertinoIcons.xmark,
                                label: 'Đóng',
                                onPressed: () => Navigator.pop(context),
                              ),
                              Expanded(
                                child: Text(
                                  'Quét mã',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: tk.fg,
                                  ),
                                ),
                              ),
                              _RoundButton(
                                icon: _torch
                                    ? CupertinoIcons.lightbulb_fill
                                    : CupertinoIcons.lightbulb_slash,
                                label: _torch ? 'Tắt đèn pin' : 'Bật đèn pin',
                                active: _torch,
                                onPressed: () =>
                                    setState(() => _torch = !_torch),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: edge,
                          right: edge,
                          bottom: 16,
                          child: _unknown
                              ? Column(
                                  children: [
                                    Text(
                                      'Không nhận ra mã này',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: tk.fg,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ví đọc được mã cửa hàng, mã nhận tiền và VietQR.',
                                      textAlign: TextAlign.center,
                                      style: subStyle(tk),
                                    ),
                                    CupertinoButton(
                                      onPressed: () =>
                                          setState(() => _unknown = false),
                                      child: const Text('Thử lại'),
                                    ),
                                  ],
                                )
                              : Text(
                                  'Đưa mã vào trong khung để quét',
                                  textAlign: TextAlign.center,
                                  style: subStyle(tk).copyWith(color: tk.fg),
                                ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF111113),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(radius),
                      ),
                    ),
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SectionHeader('Mã mẫu để thử'),
                        WCard(
                          children: [
                            for (final (icon, title, sub, onTap) in samples)
                              Row2(
                                leading: IconDisc(icon),
                                title: title,
                                subtitle: sub,
                                onTap: onTap,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool active;
  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: onPressed,
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? const Color(0xFFFFFFFF) : const Color(0x33FFFFFF),
      ),
      child: Icon(
        icon,
        size: 20,
        semanticLabel: label,
        color: active ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      ),
    ),
  );
}

/// Viewfinder corner marks.
class _Corners extends CustomPainter {
  _Corners(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    const l = 32.0;
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1, 1),
      (s.width, 0.0, -1, 1),
      (0.0, s.height, 1, -1),
      (s.width, s.height, -1, -1),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * l)
          ..lineTo(x, y)
          ..lineTo(x + dx * l, y),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color;
}

// ── Mã thanh toán ───────────────────────────────────

Future<void> _openPaymentCode(BuildContext context) async {
  final ok = await authenticate(
    context,
    AuthMethod.pin,
    title: 'Mở Mã thanh toán',
  );
  if (ok != null && context.mounted) {
    unawaited(push(context, const _PaymentCodePage()));
  }
}

class _PaymentCodePage extends StatefulWidget {
  const _PaymentCodePage();
  @override
  State<_PaymentCodePage> createState() => _PaymentCodePageState();
}

class _PaymentCodePageState extends State<_PaymentCodePage> {
  static const _life = 60;
  final _rand = Random();
  late String _code;
  int _left = _life;
  String? _sourceId; // null = Ví
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _regen();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {
        if (--_left <= 0) _regen();
      }),
    );
  }

  void _regen() {
    _code = '88${List.generate(16, (_) => _rand.nextInt(10)).join()}';
    _left = _life;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    const ink = Color(0xFF000000);
    final grouped = _code.replaceAllMapped(
      RegExp(r'.{4}(?!$)'),
      (m) => '${m[0]} ',
    );
    return AppPage(
      title: 'Mã thanh toán',
      large: false,
      children: [
        WCard(
          indent: inset,
          children: [
            Padding(
              padding: const EdgeInsets.all(inset),
              // Codes stay black on white in dark mode so scanners can read them.
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Semantics(
                      label: 'Mã vạch',
                      image: true,
                      child: SizedBox(
                        height: 72,
                        width: double.infinity,
                        child: CustomPaint(painter: _Barcode(_code)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      grouped,
                      style: const TextStyle(
                        fontSize: 17,
                        letterSpacing: .5,
                        color: ink,
                        fontFeatures: tabular,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Semantics(
                      label: 'Mã QR',
                      image: true,
                      child: SizedBox.square(
                        dimension: 200,
                        child: CustomPaint(painter: _PseudoQr(_code)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(inset, 4, 4, 4),
              child: Row(
                children: [
                  Icon(CupertinoIcons.timer, size: 17, color: tk.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Mã tự đổi sau $_left giây',
                      style: subStyle(tk).copyWith(
                        fontFeatures: tabular,
                        color: _left <= 10 ? tk.warn : null,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: () => setState(_regen),
                    child: const Text(
                      'Làm mới',
                      style: TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Note('Tăng độ sáng màn hình để thu ngân quét nhanh hơn'),
        const SectionHeader('Nguồn tiền'),
        WCard(
          children: [
            _sourceRow(
              tk,
              null,
              CupertinoIcons.money_dollar_circle_fill,
              'Ví',
              'Số dư khả dụng ${vnd(store.available)}',
            ),
            for (final s in store.sources)
              _sourceRow(
                tk,
                s.id,
                s.isCard
                    ? CupertinoIcons.creditcard
                    : CupertinoIcons.building_2_fill,
                s.bankName,
                '${s.isCard ? 'Thẻ ghi nợ' : 'Tài khoản'} •••• ${s.last4}',
              ),
          ],
        ),
      ],
    );
  }

  Widget _sourceRow(
    Tokens tk,
    String? id,
    IconData icon,
    String title,
    String sub,
  ) => Row2(
    leading: IconDisc(icon),
    title: title,
    subtitle: sub,
    chevron: false,
    onTap: () => setState(() => _sourceId = id),
    trailing: Icon(
      _sourceId == id ? CupertinoIcons.checkmark_alt : null,
      color: tk.accent,
      semanticLabel: _sourceId == id ? 'Đã chọn' : null,
    ),
  );
}

/// shortcut: looks like a QR (3 finder squares, seeded modules) but is not scannable; encode a real payload for a pilot.
class _PseudoQr extends CustomPainter {
  _PseudoQr(this.code);
  final String code;
  static const n = 25;

  @override
  void paint(Canvas canvas, Size s) {
    final m = s.width / n;
    final ink = Paint()..color = const Color(0xFF000000);
    final r = Random(code.hashCode);
    bool inFinder(int x, int y) =>
        (x < 8 || x >= n - 8) && y < 8 || x < 8 && y >= n - 8;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final on = r.nextBool();
        if (!inFinder(x, y) && on) {
          canvas.drawRect(Rect.fromLTWH(x * m, y * m, m, m), ink);
        }
      }
    }
    for (final (fx, fy) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      final o = Offset(fx * m, fy * m);
      canvas.drawRect(o & Size(7 * m, 7 * m), ink);
      canvas.drawRect(
        o + Offset(m, m) & Size(5 * m, 5 * m),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawRect(o + Offset(2 * m, 2 * m) & Size(3 * m, 3 * m), ink);
    }
  }

  @override
  bool shouldRepaint(_PseudoQr old) => old.code != code;
}

/// Bars whose widths come from the code's digits.
class _Barcode extends CustomPainter {
  _Barcode(this.code);
  final String code;

  @override
  void paint(Canvas canvas, Size s) {
    final widths = [
      for (final c in code.split('')) ...[
        1 + int.parse(c) % 3,
        1 + (int.parse(c) ~/ 3) % 3,
      ],
    ];
    final unit = s.width / widths.fold(0, (a, b) => a + b);
    final ink = Paint()..color = const Color(0xFF000000);
    var x = 0.0;
    for (var i = 0; i < widths.length; i++) {
      final w = widths[i] * unit;
      if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, 0, w, s.height), ink);
      x += w;
    }
  }

  @override
  bool shouldRepaint(_Barcode old) => old.code != code;
}
