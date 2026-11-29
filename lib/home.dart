import 'package:cupertino_ui/cupertino_ui.dart';

import 'format.dart';
import 'mock.dart';
import 'theme.dart';

/// Home (sitemap `home`): balance, shortcuts, bills due, recent recipients, recent activity.
/// Every block shares one content edge: 20pt from the screen, 16pt inside a card.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

const _edge = 20.0;
const _inset = 16.0;
const _radius = 26.0;
const _tabular = [FontFeature.tabularFigures()];

class _HomeScreenState extends State<HomeScreen> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom + 64 + 32;
    return CustomScrollView(
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text('Chào, $customerFirstName'),
          border: null,
          backgroundColor: tk.bg,
        ),
        SliverPadding(
          padding: EdgeInsets.only(top: 8, bottom: bottom),
          sliver: SliverList.list(
            children: [
              _balance(tk),
              const SizedBox(height: 12),
              _shortcuts(tk),
              _Header('Hóa đơn sắp đến hạn', tk: tk),
              _Card(tk: tk, children: [_billRow(tk)]),
              _Header('Chuyển gần đây', tk: tk),
              _recipients(tk),
              _Header('Hoạt động gần đây', tk: tk, action: 'Xem tất cả'),
              _Card(
                tk: tk,
                children: [for (final t in recentActivity) _TxRow(t, tk: tk)],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _balance(Tokens tk) => _Card(
    tk: tk,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(_inset, 14, 4, _inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Số dư khả dụng',
                  style: TextStyle(fontSize: 15, color: tk.muted),
                ),
                const Spacer(),
                CupertinoButton(
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                  onPressed: () => setState(() => _hidden = !_hidden),
                  child: Icon(
                    _hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                    size: 22,
                    color: tk.muted,
                    semanticLabel: _hidden ? 'Hiện số dư' : 'Ẩn số dư',
                  ),
                ),
              ],
            ),
            Text(
              _hidden ? '••••••• ₫' : vnd(available),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -.6,
                color: tk.fg,
                fontFeatures: _tabular,
              ),
            ),
            if (pendingOut > 0) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(CupertinoIcons.clock, size: 15, color: tk.warn),
                  const SizedBox(width: 5),
                  Text(
                    'Đang xử lý: ${_hidden ? '•••' : vnd(pendingOut)}',
                    style: TextStyle(
                      fontSize: 15,
                      color: tk.warn,
                      fontFeatures: _tabular,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ],
  );

  static const _shortcutItems = [
    (label: 'Quét mã', icon: CupertinoIcons.qrcode_viewfinder),
    (label: 'Mã thanh toán', icon: CupertinoIcons.barcode),
    (label: 'Nạp tiền', icon: CupertinoIcons.plus),
    (label: 'Rút tiền', icon: CupertinoIcons.arrow_up_to_line),
    (label: 'Chuyển tiền', icon: CupertinoIcons.arrow_right_arrow_left),
    (label: 'Hóa đơn', icon: CupertinoIcons.doc_text),
  ];

  Widget _shortcuts(Tokens tk) => _Card(
    tk: tk,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          childAspectRatio: 1.25,
          children: [
            for (final s in _shortcutItems)
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () {},
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: tk.accentTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(s.icon, size: 22, color: tk.accent),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tk.fg,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _billRow(Tokens tk) => Padding(
    padding: const EdgeInsets.all(_inset),
    child: Row(
      children: [
        _IconDisc(CupertinoIcons.bolt_fill, color: tk.warn, tk: tk),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(billDue.biller, style: _title(tk)),
              const SizedBox(height: 2),
              Text(vnd(billDue.amount), style: _sub(tk)),
              Text(billDue.due, style: _sub(tk).copyWith(color: tk.warn)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CupertinoButton.tinted(
          sizeStyle: CupertinoButtonSize.small,
          onPressed: () {},
          child: const Text('Thanh toán'),
        ),
      ],
    ),
  );

  Widget _recipients(Tokens tk) => SizedBox(
    height: 96,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: _edge - 6),
      children: [
        for (final r in recentRecipients)
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () {},
            child: SizedBox(
              width: 64,
              child: Column(
                children: [
                  _Avatar(initials: r.initials, size: 56, tk: tk),
                  const SizedBox(height: 6),
                  Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: tk.fg),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

TextStyle _title(Tokens tk) =>
    TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: tk.fg);
TextStyle _sub(Tokens tk) => TextStyle(fontSize: 15, color: tk.muted);

class _TxRow extends StatelessWidget {
  const _TxRow(this.t, {required this.tk});
  final Tx t;
  final Tokens tk;

  @override
  Widget build(BuildContext context) {
    // Truth line: every non-final or reversed transaction says its state in words.
    final (String? status, Color statusColor) = switch (t.status) {
      TxStatus.success => (null, tk.muted),
      TxStatus.pending => ('Đang xử lý', tk.warn),
      TxStatus.failed => ('Không thành công · đã hoàn tiền', tk.danger),
      TxStatus.refunded => ('Đã hoàn tiền', tk.muted),
    };
    final moneyIn = t.amount > 0;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _inset, vertical: 12),
        child: Row(
          children: [
            _IconDisc(t.icon, color: tk.accent, tk: tk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _title(tk),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    status ?? t.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _sub(tk).copyWith(color: statusColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              vnd(t.amount, sign: true),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                fontFeatures: _tabular,
                color: moneyIn ? tk.positive : tk.fg,
                decoration: t.status == TxStatus.failed
                    ? TextDecoration.lineThrough
                    : null,
                decorationColor: tk.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.tk, required this.children});
  final Tokens tk;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: _edge),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: tk.card,
      borderRadius: BorderRadius.circular(_radius),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            Container(
              height: .5,
              margin: const EdgeInsets.only(left: _inset + 40 + 12),
              color: tk.line,
            ),
          children[i],
        ],
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.text, {required this.tk, this.action});
  final String text;
  final String? action;
  final Tokens tk;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(_edge + 4, 24, _edge - 4, 8),
    child: Row(
      children: [
        Semantics(
          header: true,
          child: Text(
            text,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: tk.fg,
            ),
          ),
        ),
        const Spacer(),
        if (action != null)
          CupertinoButton(
            minimumSize: const Size(44, 32),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            onPressed: () {},
            child: Text(
              action!,
              style: TextStyle(fontSize: 15, color: tk.accent),
            ),
          ),
      ],
    ),
  );
}

class _IconDisc extends StatelessWidget {
  const _IconDisc(this.icon, {required this.color, required this.tk});
  final IconData icon;
  final Color color;
  final Tokens tk;
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: 20, color: color),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, required this.size, required this.tk});
  final String initials;
  final double size;
  final Tokens tk;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: tk.accentTint, shape: BoxShape.circle),
    child: Text(
      initials,
      style: TextStyle(
        color: tk.accent,
        fontWeight: FontWeight.w600,
        fontSize: size * .36,
      ),
    ),
  );
}
