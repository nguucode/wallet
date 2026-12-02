import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'flow.dart';
import 'home.dart';
import 'screens/history.dart';
import 'screens/me.dart';
import 'screens/notifications.dart';
import 'screens/onboarding.dart';
import 'screens/pay.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

void main() => runApp(const WalletApp());

/// Inside the app.ontheshore.biz hub (`?frame=1`) the hub draws the status bar,
/// Dynamic Island and home indicator, so the app reserves iPhone 17 insets itself.
final _inHubFrame = Uri.base.queryParameters['frame'] == '1';
const _hubInsets = EdgeInsets.only(top: 62, bottom: 34);

class WalletApp extends StatelessWidget {
  const WalletApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Light and dark follow the system; UI is Vietnamese only.
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final tk = dark ? Tokens.dark : Tokens.light;
    return CupertinoApp(
      title: 'Wallet',
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: const bool.fromEnvironment('PERF'),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalCupertinoLocalizations.delegates,
      theme: CupertinoThemeData(
        primaryColor: tk.accent,
        scaffoldBackgroundColor: tk.bg,
        barBackgroundColor: tk.bg.withValues(alpha: .9),
        textTheme: webTextTheme(tk.accent),
      ),
      builder: _inHubFrame
          ? (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(padding: _hubInsets, viewPadding: _hubInsets),
              child: child!,
            )
          : null,
      // Signed out (onboarding or after Đăng xuất) the app root is the onboarding flow.
      home: Watch(
        builder: (_) => store.signedIn ? const Shell() : const OnboardingFlow(),
      ),
    );
  }
}

/// Tab bar from spec/ia/sitemap.yaml `tabBar`; Quét mã sits in the centre.
const _tabs = [
  (label: 'Trang chủ', icon: CupertinoIcons.house),
  (label: 'Lịch sử', icon: CupertinoIcons.clock),
  (label: 'Quét mã', icon: CupertinoIcons.qrcode_viewfinder),
  (label: 'Thông báo', icon: CupertinoIcons.bell),
  (label: 'Tôi', icon: CupertinoIcons.person_crop_circle),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    Nav.txDetail = openTxDetail;
    Nav.linkSource = openLinkSource;
    Nav.limits = openLimits;
    Nav.onboarding = openOnboarding;
    Nav.history = (context) {
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      setState(() => _tab = 1);
    };
  }

  Future<void> _select(int i) async {
    // Quét mã opens full screen over the shell instead of becoming a tab page.
    if (i == 2) {
      if (await passGate(context) && mounted) openScan(context);
      return;
    }
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return CupertinoPageScaffold(
      child: Stack(
        children: [
          RepaintBoundary(
            child: IndexedStack(
              index: _tab,
              children: const [
                HomeScreen(),
                HistoryTab(),
                SizedBox(),
                NotificationsTab(),
                MeTab(),
              ],
            ),
          ),
          // iOS 26+ scroll-edge effect: content fades out under the status bar.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top + 20,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .7, 1],
                    colors: [
                      tk.bg,
                      tk.bg.withValues(alpha: .85),
                      tk.bg.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Watch(
            builder: (_) =>
                _GlassTabBar(index: _tab, unread: store.unread, onTap: _select),
          ),
        ],
      ),
    );
  }
}

/// Floating Liquid Glass–style tab bar (iOS 26/27). Single blurred surface.
class _GlassTabBar extends StatelessWidget {
  const _GlassTabBar({
    required this.index,
    required this.unread,
    required this.onTap,
  });
  final int index, unread;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final bottom = math.max(MediaQuery.paddingOf(context).bottom - 13, 12.0);
    // UITabBar behaviour: labels keep their size, and at Accessibility text
    // sizes a long press shows the item in the large content viewer.
    final large = axText(context);
    OverlayEntry? viewer;
    void showViewer(int i) {
      viewer = OverlayEntry(
        builder: (_) =>
            _LargeContent(icon: _tabs[i].icon, label: _tabs[i].label),
      );
      Overlay.of(context).insert(viewer!);
    }

    void hideViewer(int i) {
      viewer?.remove();
      viewer = null;
      onTap(i);
    }

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: MediaQuery.withNoTextScaling(
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: tk.glass,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: tk.glassLine),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == index,
                          label: i == 3 && unread > 0
                              ? '${_tabs[i].label}, $unread chưa đọc'
                              : _tabs[i].label,
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(i),
                            onLongPressStart: large
                                ? (_) => showViewer(i)
                                : null,
                            onLongPressEnd: large ? (_) => hideViewer(i) : null,
                            child: Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: i == index ? tk.accentTint : null,
                                borderRadius: BorderRadius.circular(27),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Fixed box keeps labels on one baseline while Scan's icon is larger.
                                  SizedBox(
                                    height: 28,
                                    width: 44,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.center,
                                      children: [
                                        Icon(
                                          _tabs[i].icon,
                                          // Scan is the largest target (sitemap: emphasis center).
                                          size: i == 2 ? 28 : 24,
                                          color: i == index ? tk.accent : tk.fg,
                                        ),
                                        if (i == 3 && unread > 0)
                                          Positioned(
                                            top: -4,
                                            right: 0,
                                            child: _Badge(unread),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _tabs[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: i == index ? tk.accent : tk.fg,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The iOS large content viewer: a centred HUD with the item's icon and label
/// at the user's text size, shown while a tab is long-pressed.
class _LargeContent extends StatelessWidget {
  const _LargeContent({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return IgnorePointer(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(minWidth: 180, maxWidth: 300),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tk.card,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: tk.fg),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: tk.fg,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Tokens.badge,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      '$n',
      style: const TextStyle(
        fontSize: 11,
        color: Color(0xFFFFFFFF),
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
