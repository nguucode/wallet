import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallet/main.dart';
import 'package:wallet/ui.dart';

/// Every tab root and a transaction detail render without overflow at the
/// default size and at AX5 (body 17 → 53 pt). Text renders in Inter, a touch
/// wider than SF Pro, so passing here is conservative.
void main() {
  setUpAll(() async {
    // The default test font draws every glyph as a square; stand Inter in for the system font.
    for (final family in ['CupertinoSystemText', 'CupertinoSystemDisplay']) {
      final loader = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(rootBundle.load('fonts/Inter-$w.ttf'));
      }
      await loader.load();
    }
  });

  for (final scale in [1.0, 53 / 17]) {
    testWidgets('no overflow at text scale ${scale.toStringAsFixed(2)}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402 * 3, 874 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(const WalletApp());
      await tester.pumpAndSettle();

      Future<void> scrollThrough() async {
        for (var i = 0; i < 8; i++) {
          await tester.drag(
            find.byType(CustomScrollView).hitTestable().first,
            const Offset(0, -500),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      await scrollThrough(); // Home

      for (final tab in ['Lịch sử', 'Thông báo', 'Tôi']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        await scrollThrough();
      }

      await tester.tap(find.text('Lịch sử').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TxRow).hitTestable().first);
      await tester.pumpAndSettle();
      await scrollThrough(); // transaction detail: DetailRow stacks at AX sizes
    });
  }
}
