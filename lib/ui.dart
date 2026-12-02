import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'format.dart';
import 'store.dart';
import 'theme.dart';

/// Shared building blocks. One content edge everywhere:
/// cards sit [edge] from the screen, content sits [inset] inside a card.
const edge = 20.0;
const inset = 16.0;
const radius = 26.0;
const tabular = [FontFeature.tabularFigures()];

/// True at the Accessibility text sizes (AX1 and up), where iOS stacks
/// side-by-side label/value rows instead of squeezing them.
bool axText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(17) >= 28;

TextStyle titleStyle(Tokens tk) =>
    TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: tk.fg);
TextStyle subStyle(Tokens tk) => TextStyle(fontSize: 15, color: tk.muted);
TextStyle bodyStyle(Tokens tk) => TextStyle(fontSize: 17, color: tk.fg);

/// Rebuilds when the store changes.
class Watch extends StatelessWidget {
  const Watch({super.key, required this.builder});
  final Widget Function(BuildContext context) builder;
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: (c, _) => builder(c));
}

/// A pushed screen: large title, scrolling body, optional fixed bottom action.
/// Pass [large] false for flow steps (inline title).
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.bottom,
    this.large = true,
    this.trailing,
    this.leading,
    this.inTab = false,
  });
  final String title;

  /// Tab root: leaves room for the floating tab bar.
  final bool inTab;
  final List<Widget> children;
  final Widget? bottom;
  final bool large;
  final Widget? trailing, leading;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final pad = MediaQuery.paddingOf(context).bottom;
    final list = SliverPadding(
      padding: EdgeInsets.only(
        top: 8,
        bottom: (bottom == null ? pad : 0) + 24 + (inTab ? 72 : 0),
      ),
      sliver: SliverList.list(children: children),
    );
    return CupertinoPageScaffold(
      backgroundColor: tk.bg,
      navigationBar: large
          ? null
          : CupertinoNavigationBar(
              middle: Text(title),
              border: null,
              backgroundColor: tk.bg.withValues(alpha: .92),
              trailing: trailing,
              leading: leading,
            ),
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                if (large)
                  CupertinoSliverNavigationBar(
                    // Tab roots share one route inside the shell's IndexedStack; unique hero tags would clash.
                    transitionBetweenRoutes: !inTab,
                    largeTitle: Text(title),
                    border: null,
                    backgroundColor: tk.bg,
                    trailing: trailing,
                    leading: leading,
                  )
                else
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.paddingOf(context).top + 44,
                    ),
                  ),
                list,
              ],
            ),
          ),
          if (bottom != null)
            Padding(
              padding: EdgeInsets.fromLTRB(edge, 8, edge, pad + 12),
              child: bottom,
            ),
        ],
      ),
    );
  }
}

/// White grouped card; children are separated by hairlines indented past a leading icon.
class WCard extends StatelessWidget {
  const WCard({
    super.key,
    required this.children,
    this.indent = inset + 40 + 12,
  });
  final List<Widget> children;
  final double indent;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: edge),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tk.card,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Container(
                height: .5,
                margin: EdgeInsets.only(left: indent),
                color: tk.line,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Padded block inside a [WCard].
class Pad extends StatelessWidget {
  const Pad({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(inset), child: child);
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final header = Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: tk.fg,
        ),
      ),
    );
    final button = action == null
        ? null
        : CupertinoButton(
            minimumSize: const Size(44, 32),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            onPressed: onAction,
            child: Text(
              action!,
              style: TextStyle(fontSize: 15, color: tk.accent),
            ),
          );
    // At AX sizes the action drops under the header so the header keeps the full width.
    final stack = button != null && axText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(edge + 4, 24, edge - 4, 8),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                Transform.translate(offset: const Offset(-4, 0), child: button),
              ],
            )
          : Row(
              children: [
                Expanded(child: header),
                ?button,
              ],
            ),
    );
  }
}

/// Small muted note under a card, aligned to the content edge.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(edge + inset, 8, edge + inset, 0),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: color ?? tk.muted),
      ),
    );
  }
}

class IconDisc extends StatelessWidget {
  const IconDisc(this.icon, {super.key, this.color, this.size = 40});
  final IconData icon;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Tokens.of(context).accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size / 2, color: c),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.initials, {super.key, this.size = 40});
  final String initials;
  final double size;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tk.accentTint, shape: BoxShape.circle),
      child: Text(
        initials,
        textScaler:
            TextScaler.noScaling, // a picture stand-in inside a fixed disc
        style: TextStyle(
          color: tk.accent,
          fontWeight: FontWeight.w600,
          fontSize: size * .36,
        ),
      ),
    );
  }
}

/// Tappable row: leading, title, subtitle, trailing, chevron when [onTap] navigates.
class Row2 extends StatelessWidget {
  const Row2({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.onTap,
    this.chevron = true,
  });
  final Widget? leading, trailing;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    // At AX sizes a text value (amount, date, pill) drops under the title;
    // controls and icons stay trailing.
    final stack =
        axText(context) &&
        trailing != null &&
        trailing is! Icon &&
        trailing is! CupertinoSwitch &&
        trailing is! CupertinoButton &&
        trailing is! CupertinoActivityIndicator;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 12),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle(tk),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: subStyle(tk).copyWith(color: subtitleColor),
                  ),
                ],
                if (stack) ...[const SizedBox(height: 2), trailing!],
              ],
            ),
          ),
          if (trailing != null && !stack) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
          if (onTap != null && chevron) ...[
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_forward, size: 16, color: tk.muted),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: row,
    );
  }
}

/// Label on the left, value on the right (LabeledContent).
class DetailRow extends StatelessWidget {
  const DetailRow(
    this.label,
    this.value, {
    super.key,
    this.valueColor,
    this.strong = false,
  });
  final String label, value;
  final Color? valueColor;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final labelText = Text(label, style: subStyle(tk).copyWith(fontSize: 17));
    final stack = axText(context);
    final valueText = Text(
      value,
      textAlign: stack ? TextAlign.left : TextAlign.right,
      style: TextStyle(
        fontSize: 17,
        color: valueColor ?? tk.fg,
        fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
        fontFeatures: tabular,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 12),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelText, const SizedBox(height: 2), valueText],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labelText,
                const SizedBox(width: 16),
                Expanded(child: valueText),
              ],
            ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: CupertinoButton.filled(
      sizeStyle: CupertinoButtonSize.large,
      borderRadius: BorderRadius.circular(100),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: CupertinoButton.tinted(
      sizeStyle: CupertinoButtonSize.large,
      borderRadius: BorderRadius.circular(100),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
}

/// Status words, coloured by meaning.
Color statusColor(Tokens tk, TxStatus s) => switch (s) {
  TxStatus.success => tk.positive,
  TxStatus.pending => tk.warn,
  TxStatus.failed => tk.danger,
  TxStatus.refunded => tk.muted,
};

IconData txIcon(TxType t) => switch (t) {
  TxType.topup => CupertinoIcons.plus,
  TxType.withdraw => CupertinoIcons.arrow_up_to_line,
  TxType.p2pOut => CupertinoIcons.arrow_up_right,
  TxType.p2pIn => CupertinoIcons.arrow_down_left,
  TxType.bankTransfer => CupertinoIcons.building_2_fill,
  TxType.qrMerchant => CupertinoIcons.qrcode,
  TxType.bill => CupertinoIcons.bolt_fill,
  TxType.refund => CupertinoIcons.arrow_uturn_left,
};

String two(int v) => v.toString().padLeft(2, '0');
String hhmm(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String ddmmyyyy(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

/// "08:12", "Hôm qua", "24/11" relative to now.
String shortWhen(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) {
    final m = n.difference(d).inMinutes;
    if (m < 60) return m <= 1 ? 'Vừa xong' : '$m phút trước';
    return hhmm(d);
  }
  if (diff == 1) return 'Hôm qua';
  return d.year == n.year ? '${two(d.day)}/${two(d.month)}' : ddmmyyyy(d);
}

/// One transaction row (Home, History, search). Truth line: non-final states say so in words.
class TxRow extends StatelessWidget {
  const TxRow(this.t, {super.key, this.onTap});
  final Tx t;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final (String? status, Color color) = switch (t.status) {
      TxStatus.success => (null, tk.muted),
      TxStatus.pending => ('Đang xử lý', tk.warn),
      TxStatus.failed => ('Không thành công · đã hoàn tiền', tk.danger),
      TxStatus.refunded => ('Đã hoàn tiền', tk.muted),
    };
    return Row2(
      leading: IconDisc(txIcon(t.type)),
      title: t.counterparty,
      subtitle: status ?? '${typeLabel[t.type]} · ${shortWhen(t.createdAt)}',
      subtitleColor: color,
      chevron: false,
      onTap: onTap,
      trailing: Text(
        vnd(t.signed, sign: true),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          fontFeatures: tabular,
          color: t.isIn ? tk.positive : tk.fg,
          decoration: t.status == TxStatus.failed
              ? TextDecoration.lineThrough
              : null,
          decorationColor: tk.muted,
        ),
      ),
    );
  }
}

/// iOS-style text field on a card row.
class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.controller,
    this.placeholder,
    this.keyboardType,
    this.onChanged,
    this.maxLength,
    this.autofocus = false,
    this.prefix,
    this.inputFormatters,
  });
  final TextEditingController controller;
  final String? placeholder;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final int? maxLength;
  final bool autofocus;
  final Widget? prefix;
  final List<TextInputFormatter>? inputFormatters;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return CupertinoTextField(
      controller: controller,
      placeholder: placeholder,
      keyboardType: keyboardType,
      onChanged: onChanged,
      maxLength: maxLength,
      autofocus: autofocus,
      prefix: prefix,
      inputFormatters: inputFormatters,
      padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 14),
      style: bodyStyle(tk),
      decoration: null,
      clearButtonMode: OverlayVisibilityMode.editing,
    );
  }
}

/// Simple modal message (gates, errors, confirmations).
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? body,
  String ok = 'OK',
  String? cancel,
  bool destructive = false,
}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    builder: (c) => CupertinoAlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        if (cancel != null)
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(c, false),
            child: Text(cancel),
          ),
        CupertinoDialogAction(
          isDefaultAction: !destructive,
          isDestructiveAction: destructive,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<T?> push<T>(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<T>(CupertinoPageRoute(builder: (_) => page));

/// Sheet with an iOS header: Huỷ on the left, title in the middle.
Future<T?> showSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext) builder,
}) => showCupertinoSheet<T>(
  context: context,
  scrollableBuilder: (c, _) {
    final tk = Tokens.of(c);
    return CupertinoPageScaffold(
      backgroundColor: tk.bg,
      navigationBar: CupertinoNavigationBar(
        middle: Text(title),
        border: null,
        backgroundColor: tk.bg,
        automaticallyImplyLeading: false,
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.pop(c),
          child: const Text('Hủy'),
        ),
      ),
      child: SafeArea(child: builder(c)),
    );
  },
);
