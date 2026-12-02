import 'package:cupertino_ui/cupertino_ui.dart';

import 'flow.dart';
import 'format.dart';
import 'rules.dart';
import 'screens/bills.dart';
import 'screens/history.dart';
import 'screens/money.dart';
import 'screens/pay.dart';
import 'screens/transfer.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Home (sitemap `home`): balance, shortcuts, gate, bills due, recent recipients, recent activity.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final now = DateTime.now();
        final gate = store.gate;
        final due = store.bills
            .where(
              (b) =>
                  b.status == BillStatus.due &&
                  b.dueDate.difference(now).inDays <= 7,
            )
            .toList();
        final seen = <String>{};
        final recipients = [
          for (final t in store.sorted)
            if (t.type == TxType.p2pOut && seen.add(t.counterparty))
              store.contacts.where((c) => c.name == t.counterparty).firstOrNull,
        ].whereType<Contact>().take(6).toList();
        // Edge case from persona.md: the 40-character name, to prove the rail truncates.
        final longName = store.contacts
            .where((c) => c.name.length > 35)
            .firstOrNull;
        if (longName != null && !recipients.contains(longName)) {
          recipients.insert(recipients.length.clamp(0, 2), longName);
        }
        for (final c in store.contacts.where((c) => c.hasWallet)) {
          if (recipients.length >= 6) break;
          if (!recipients.contains(c)) recipients.add(c);
        }
        final bottom = MediaQuery.paddingOf(context).bottom + 64 + 32;
        return CustomScrollView(
          slivers: [
            CupertinoSliverNavigationBar(
              transitionBetweenRoutes: false,
              largeTitle: Text('Chào, ${store.firstName}'),
              border: null,
              backgroundColor: tk.bg,
            ),
            SliverPadding(
              padding: EdgeInsets.only(top: 8, bottom: bottom),
              sliver: SliverList.list(
                children: [
                  _Balance(tk: tk),
                  const SizedBox(height: 12),
                  _Shortcuts(tk: tk),
                  if (gate != null) ...[
                    const SectionHeader('Cần xử lý'),
                    _GateCard(gate),
                  ],
                  if (due.isNotEmpty) ...[
                    SectionHeader(
                      'Hóa đơn sắp đến hạn',
                      action: 'Tất cả',
                      onAction: () => openBills(context),
                    ),
                    WCard(
                      children: [for (final b in due) _BillRow(b, now: now)],
                    ),
                  ],
                  const SectionHeader('Chuyển gần đây'),
                  _Recipients(recipients, tk: tk),
                  SectionHeader(
                    'Hoạt động gần đây',
                    action: 'Xem tất cả',
                    onAction: () => Nav.history(context),
                  ),
                  WCard(
                    children: [
                      for (final t in store.sorted.take(5))
                        TxRow(t, onTap: () => openTxDetail(context, t)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.tk});
  final Tokens tk;
  @override
  Widget build(BuildContext context) {
    final hidden = store.balanceHidden;
    return WCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(inset, 14, 4, inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Số dư khả dụng',
                      style: TextStyle(fontSize: 15, color: tk.muted),
                    ),
                  ),
                  CupertinoButton(
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    onPressed: store.toggleBalance,
                    child: Icon(
                      hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                      size: 22,
                      color: tk.muted,
                      semanticLabel: hidden ? 'Hiện số dư' : 'Ẩn số dư',
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hidden ? '••••••• ₫' : vnd(store.available),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.6,
                    color: tk.fg,
                    fontFeatures: tabular,
                  ),
                ),
              ),
              if (store.pendingOut > 0) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(CupertinoIcons.clock, size: 15, color: tk.warn),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'Đang xử lý: ${hidden ? '•••' : vnd(store.pendingOut)}',
                        style: TextStyle(
                          fontSize: 15,
                          color: tk.warn,
                          fontFeatures: tabular,
                        ),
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
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.tk});
  final Tokens tk;

  @override
  Widget build(BuildContext context) {
    // Money actions stop at the gate first (rules.md#gates); browsing bills is never gated.
    Future<void> gated(void Function(BuildContext) open) async {
      if (await passGate(context) && context.mounted) open(context);
    }

    final items = [
      ('Quét mã', CupertinoIcons.qrcode_viewfinder, () => gated(openScan)),
      ('Mã thanh toán', CupertinoIcons.barcode, () => gated(openPaymentCode)),
      ('Nạp tiền', CupertinoIcons.plus, () => gated(openTopup)),
      ('Rút tiền', CupertinoIcons.arrow_up_to_line, () => gated(openWithdraw)),
      (
        'Chuyển tiền',
        CupertinoIcons.arrow_right_arrow_left,
        () => gated(openTransfer),
      ),
      ('Hóa đơn', CupertinoIcons.doc_text, () => openBills(context)),
    ];
    // Cells size to their label; from AX3 a word like "Chuyển" no longer fits a third of the card.
    final cols = MediaQuery.textScalerOf(context).scale(13) >= 30 ? 2 : 3;
    return WCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              for (var r = 0; r < items.length; r += cols)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (label, icon, onTap) in items.skip(r).take(cols))
                      Expanded(
                        child: CupertinoButton(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                          onPressed: onTap,
                          child: Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: tk.accentTint,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(icon, size: 22, color: tk.accent),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: tk.fg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GateCard extends StatelessWidget {
  const _GateCard(this.gate);
  final Gate gate;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final (title, body, action) = gateText[gate]!;
    return WCard(
      children: [
        Pad(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconDisc(
                    CupertinoIcons.exclamationmark_shield_fill,
                    color: tk.warn,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(title, style: titleStyle(tk))),
                ],
              ),
              const SizedBox(height: 8),
              Text(body, style: subStyle(tk)),
              if (action != null) ...[
                const SizedBox(height: 12),
                SecondaryButton(
                  action,
                  onPressed: () => gate == Gate.noSource
                      ? Nav.linkSource(context)
                      : Nav.onboarding(context),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow(this.b, {required this.now});
  final Bill b;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final days = DateTime(
      b.dueDate.year,
      b.dueDate.month,
      b.dueDate.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    final stack = axText(context);
    final pay = CupertinoButton.tinted(
      sizeStyle: CupertinoButtonSize.small,
      onPressed: () => openBill(context, b),
      child: const Text('Thanh toán'),
    );
    return Padding(
      padding: const EdgeInsets.all(inset),
      child: Row(
        children: [
          IconDisc(CupertinoIcons.bolt_fill, color: tk.warn),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.biller.name, style: titleStyle(tk)),
                const SizedBox(height: 2),
                Text(vnd(b.amount), style: subStyle(tk)),
                Text(
                  'Hạn ${two(b.dueDate.day)}/${two(b.dueDate.month)} · ${days <= 0 ? 'hôm nay' : 'còn $days ngày'}',
                  style: subStyle(tk).copyWith(color: tk.warn),
                ),
                if (stack) ...[const SizedBox(height: 8), pay],
              ],
            ),
          ),
          if (!stack) ...[const SizedBox(width: 8), pay],
        ],
      ),
    );
  }
}

class _Recipients extends StatelessWidget {
  const _Recipients(this.people, {required this.tk});
  final List<Contact> people;
  final Tokens tk;
  @override
  Widget build(BuildContext context) {
    // Name column widens with text size so a large-text name still shows more than two letters.
    final w = (MediaQuery.textScalerOf(context).scale(12) / 12 * 64).clamp(
      64.0,
      112.0,
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: edge - 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in people)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: () async {
                if (await passGate(context) && context.mounted) {
                  openTransferWallet(context, contact: c);
                }
              },
              child: SizedBox(
                width: w,
                child: Column(
                  children: [
                    Avatar(c.initials, size: 56),
                    const SizedBox(height: 6),
                    Text(
                      c.name,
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
}
