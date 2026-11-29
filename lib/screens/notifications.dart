import 'package:cupertino_ui/cupertino_ui.dart';

import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'bills.dart';
import 'history.dart';
import 'support.dart';

// Area C: Thông báo (tab).
class NotificationsTab extends StatelessWidget {
  const NotificationsTab({super.key});
  @override
  Widget build(BuildContext context) => const _Notifications();
}

/// Saved views (sitemap `notifications.savedViews`).
const _views = <(String, Set<NotificationKind>?)>[
  ('Tất cả', null),
  ('Giao dịch', {NotificationKind.balanceChange}),
  ('Bảo mật', {NotificationKind.security, NotificationKind.newDeviceLogin}),
  ('Hóa đơn', {NotificationKind.billDue}),
];

IconData _icon(NotificationKind k) => switch (k) {
  NotificationKind.balanceChange => CupertinoIcons.arrow_right_arrow_left,
  NotificationKind.newDeviceLogin => CupertinoIcons.device_phone_portrait,
  NotificationKind.idExpiring => CupertinoIcons.person_crop_rectangle,
  NotificationKind.billDue => CupertinoIcons.doc_text,
  NotificationKind.security => CupertinoIcons.lock_shield,
  NotificationKind.supportUpdate => CupertinoIcons.chat_bubble_2,
};

class _Notifications extends StatefulWidget {
  const _Notifications();
  @override
  State<_Notifications> createState() => _NotificationsState();
}

class _NotificationsState extends State<_Notifications> {
  int _view = 0;

  void _open(AppNotification n) {
    store.markRead(n);
    final tx = n.txId == null ? null : store.tx(n.txId!);
    if (tx != null) return openTxDetail(context, tx);
    switch (n.kind) {
      case NotificationKind.billDue:
        final bill = store.bills
            .where((b) => b.status == BillStatus.due)
            .firstOrNull;
        if (bill != null) openBill(context, bill);
      case NotificationKind.supportUpdate:
        openSupport(context);
      default:
    }
  }

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final kinds = _views[_view].$2;
        final shown =
            store.notifications
                .where((n) => kinds == null || kinds.contains(n.kind))
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return AppPage(
          title: 'Thông báo',
          inTab: true,
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: store.unread == 0 ? null : store.markAllRead,
            child: const Text('Đọc hết'),
          ),
          children: [
            ChipRow(
              labels: [for (final v in _views) v.$1],
              selected: _view,
              onSelect: (i) => setState(() => _view = i),
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              const EmptyCard(
                icon: CupertinoIcons.bell,
                title: 'Chưa có thông báo',
                body: 'Thông báo mới sẽ hiện ở đây.',
              )
            else
              WCard(
                children: [
                  for (final n in shown)
                    Row2(
                      leading: IconDisc(
                        _icon(n.kind),
                        color: n.kind == NotificationKind.billDue
                            ? tk.warn
                            : null,
                      ),
                      title: n.title,
                      subtitle: n.body,
                      chevron: false,
                      onTap: () => _open(n),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            shortWhen(n.createdAt),
                            style: TextStyle(fontSize: 13, color: tk.muted),
                          ),
                          if (!n.read) ...[
                            const SizedBox(height: 6),
                            Semantics(
                              label: 'chưa đọc',
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: tk.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ],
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
