import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// App color tokens. One accent (violet, the brand tint kept from the IA era);
/// everything else is neutral so money states read first.
class Tokens {
  const Tokens({
    required this.bg,
    required this.card,
    required this.fg,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentTint,
    required this.glass,
    required this.glassLine,
    required this.positive,
    required this.warn,
    required this.danger,
  });

  final Color bg, card, fg, muted, line;
  final Color accent, accentTint, glass, glassLine;

  /// Money-state colors: in, pending, failed. Light values darkened from iOS system colors for AA on white.
  final Color positive, warn, danger;

  static const light = Tokens(
    bg: Color(0xFFF2F2F7),
    card: Color(0xFFFFFFFF),
    fg: Color(0xFF000000),
    muted: Color(0xFF6C6C70),
    line: Color(0xFFE5E5EA),
    accent: Color(0xFF5B2BE0),
    accentTint: Color(0xFFEDE7FC),
    glass: Color(0xB8FFFFFF),
    glassLine: Color(0x14000000),
    positive: Color(0xFF248A3D),
    warn: Color(0xFFB25000),
    danger: Color(0xFFD70015),
  );

  static const dark = Tokens(
    bg: Color(0xFF000000),
    card: Color(0xFF1C1C1E),
    fg: Color(0xFFFFFFFF),
    muted: Color(0xFF98989F),
    line: Color(0xFF38383A),
    accent: Color(0xFFA68BFF),
    accentTint: Color(0xFF2A2142),
    glass: Color(0xB81C1C1E),
    glassLine: Color(0x1AFFFFFF),
    positive: Color(0xFF30D158),
    warn: Color(0xFFFFB340),
    danger: Color(0xFFFF6961),
  );

  /// iOS badge red, darkened so white 11pt text passes 4.5:1.
  static const badge = Color(0xFFD70015);

  static Tokens of(BuildContext context) =>
      CupertinoTheme.brightnessOf(context) == Brightness.dark ? dark : light;
}

/// Text theme for web: every Cupertino style switched to bundled Inter.
/// On iOS returns null so the system font (SF) is used.
CupertinoTextThemeData? webTextTheme(Color primary) {
  if (!kIsWeb) return null;
  final d = CupertinoTextThemeData(primaryColor: primary);
  TextStyle inter(TextStyle s) => s.copyWith(fontFamily: 'Inter');
  return CupertinoTextThemeData(
    primaryColor: primary,
    textStyle: inter(d.textStyle),
    actionTextStyle: inter(d.actionTextStyle),
    actionSmallTextStyle: inter(d.actionSmallTextStyle),
    tabLabelTextStyle: inter(d.tabLabelTextStyle),
    navTitleTextStyle: inter(d.navTitleTextStyle),
    navLargeTitleTextStyle: inter(d.navLargeTitleTextStyle),
    navActionTextStyle: inter(d.navActionTextStyle),
    pickerTextStyle: inter(d.pickerTextStyle),
    dateTimePickerTextStyle: inter(d.dateTimePickerTextStyle),
  );
}
