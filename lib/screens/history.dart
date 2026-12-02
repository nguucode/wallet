import 'package:cupertino_ui/cupertino_ui.dart';

import '../flow.dart';
import '../format.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'support.dart';
import 'transfer.dart';

// Area C: Lịch sử (tab), Chi tiết giao dịch, Biên lai.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key});
  @override
  Widget build(BuildContext context) => const _History();
}

void openTxDetail(BuildContext context, Tx tx) => push(context, _TxDetail(tx));

/// Saved views (sitemap `history.savedViews`). Pending and failed stay under Tất cả.
const _views = <(String, bool Function(Tx))>[
  ('Tất cả', _all),
  ('Tiền vào', _isIn),
  ('Tiền ra', _isOut),
  ('Đang xử lý', _isPending),
  ('Không thành công', _isFailed),
];
bool _all(Tx t) => true;
bool _isIn(Tx t) => t.isIn;
bool _isOut(Tx t) => !t.isIn;
bool _isPending(Tx t) => t.status == TxStatus.pending;
bool _isFailed(Tx t) => t.status == TxStatus.failed;

const _weekdays = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];

/// "Hôm nay", "Hôm qua", "Thứ Hai, 24/11".
String dayLabel(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final diff = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'Hôm nay';
  if (diff == 1) return 'Hôm qua';
  return '${_weekdays[d.weekday - 1]}, ${two(d.day)}/${two(d.month)}';
}

/// Horizontally scrolling saved-view chips (History, Notifications).
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: edge),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                selected: i == selected,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => onSelect(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? tk.accent : tk.card,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: i == selected ? tk.card : tk.fg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Empty state inside a card.
class EmptyCard extends StatelessWidget {
  const EmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title, body;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return WCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 32),
          child: Column(
            children: [
              IconDisc(icon, color: tk.muted, size: 56),
              const SizedBox(height: 12),
              Text(title, style: titleStyle(tk), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(body, style: subStyle(tk), textAlign: TextAlign.center),
            ],
          ),
        ),
      ],
    );
  }
}

class _History extends StatefulWidget {
  const _History();
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  int _view = 0;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  TxType? _type;

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final months = [
      for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i),
    ];
    final picked = await showCupertinoModalPopup<DateTime>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: const Text('Chọn tháng'),
        actions: [
          for (final m in months)
            CupertinoActionSheetAction(
              isDefaultAction: m == _month,
              onPressed: () => Navigator.pop(c, m),
              child: Text('Tháng ${m.month}/${m.year}'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c),
          child: const Text('Hủy'),
        ),
      ),
    );
    if (picked != null) setState(() => _month = picked);
  }

  Future<void> _pickType() async {
    // Wrapped in a record so "every type" (null) can be told apart from a dismissed sheet.
    final picked = await showCupertinoModalPopup<(TxType?,)>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: const Text('Loại giao dịch'),
        actions: [
          CupertinoActionSheetAction(
            isDefaultAction: _type == null,
            onPressed: () => Navigator.pop(c, (null,)),
            child: const Text('Mọi loại'),
          ),
          for (final e in typeLabel.entries)
            CupertinoActionSheetAction(
              isDefaultAction: e.key == _type,
              onPressed: () => Navigator.pop(c, (e.key,)),
              child: Text(e.value),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c),
          child: const Text('Hủy'),
        ),
      ),
    );
    if (picked != null) setState(() => _type = picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        // Only the chosen month is filtered and built (~25 rows), never all ~260.
        final month =
            store.txs
                .where(
                  (t) =>
                      t.createdAt.year == _month.year &&
                      t.createdAt.month == _month.month &&
                      (_type == null || t.type == _type),
                )
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final counted = month.where((t) => t.status != TxStatus.failed);
        final moneyIn = counted
            .where((t) => t.isIn)
            .fold(0, (s, t) => s + t.amount);
        final moneyOut = counted
            .where((t) => !t.isIn)
            .fold(0, (s, t) => s + t.amount + t.fee);
        final shown = month.where(_views[_view].$2).toList();

        final groups = <Widget>[];
        for (var i = 0; i < shown.length;) {
          final d = shown[i].createdAt;
          final day = <Tx>[];
          while (i < shown.length &&
              shown[i].createdAt.year == d.year &&
              shown[i].createdAt.month == d.month &&
              shown[i].createdAt.day == d.day) {
            day.add(shown[i++]);
          }
          groups
            ..add(SectionHeader(dayLabel(d)))
            ..add(
              WCard(
                children: [
                  for (final t in day)
                    TxRow(t, onTap: () => openTxDetail(context, t)),
                ],
              ),
            );
        }

        return AppPage(
          title: 'Lịch sử',
          inTab: true,
          children: [
            ChipRow(
              labels: [for (final v in _views) v.$1],
              selected: _view,
              onSelect: (i) => setState(() => _view = i),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(edge, 4, edge, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  _FilterButton(
                    'Tháng ${_month.month}/${_month.year}',
                    onTap: _pickMonth,
                  ),
                  _FilterButton(
                    _type == null ? 'Mọi loại' : typeLabel[_type]!,
                    onTap: _pickType,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            WCard(
              children: [
                Pad(
                  child: Row(
                    children: [
                      Expanded(
                        child: _Sum(
                          'Tiền vào',
                          vnd(moneyIn, sign: true),
                          tk.positive,
                        ),
                      ),
                      Expanded(child: _Sum('Tiền ra', vnd(-moneyOut), tk.fg)),
                    ],
                  ),
                ),
              ],
            ),
            if (shown.isEmpty) ...[
              const SizedBox(height: 24),
              const EmptyCard(
                icon: CupertinoIcons.clock,
                title: 'Không có giao dịch nào',
                body: 'Thử chọn tháng khác hoặc bỏ bớt bộ lọc.',
              ),
            ] else
              ...groups,
          ],
        );
      },
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: tk.accentTint,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: tk.accent,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(CupertinoIcons.chevron_down, size: 13, color: tk.accent),
          ],
        ),
      ),
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.label, this.value, this.color);
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: subStyle(tk)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: tabular,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Detail ─────────────────────────────────────────

IconData _statusIcon(TxStatus s) => switch (s) {
  TxStatus.success => CupertinoIcons.checkmark_circle_fill,
  TxStatus.pending => CupertinoIcons.clock_fill,
  TxStatus.failed => CupertinoIcons.xmark_circle_fill,
  TxStatus.refunded => CupertinoIcons.arrow_uturn_left_circle_fill,
};

const _authLabel = {
  AuthMethod.pin: 'Mã PIN',
  AuthMethod.deviceBiometric: 'Face ID',
  AuthMethod.faceMatch: 'Xác thực khuôn mặt',
};

const _detailLabel = {
  TxType.topup: 'Tài khoản',
  TxType.withdraw: 'Tài khoản',
  TxType.p2pOut: 'Số điện thoại',
  TxType.p2pIn: 'Số điện thoại',
  TxType.bankTransfer: 'Tài khoản',
  TxType.qrMerchant: 'Danh mục',
  TxType.bill: 'Mã khách hàng',
  TxType.refund: 'Nội dung',
};

String _when(DateTime d) => '${hhmm(d)} · ${ddmmyyyy(d)}';
String _amount(Tx t) => vnd(t.isIn ? t.amount : -t.amount, sign: true);

/// Rows shared by the detail and the receipt.
List<Widget> _keyRows(Tx t) => [
  DetailRow('Loại', typeLabel[t.type]!),
  DetailRow(t.isIn ? 'Từ' : 'Đến', t.counterparty),
  if (t.counterpartyDetail.isNotEmpty)
    DetailRow(_detailLabel[t.type]!, t.counterpartyDetail),
  if (t.message.isNotEmpty) DetailRow('Lời nhắn', t.message),
  DetailRow('Phí', t.fee == 0 ? 'Miễn phí' : vnd(t.fee)),
];

class _TxDetail extends StatelessWidget {
  const _TxDetail(this.t);
  final Tx t;

  Future<void> _sendAgain(BuildContext context) async {
    if (!await passGate(context) || !context.mounted) return;
    if (t.type == TxType.p2pOut) {
      openTransferWallet(
        context,
        contact: store.contacts
            .where((c) => c.name == t.counterparty)
            .firstOrNull,
      );
    } else {
      final r = store.bankRecipients
          .where((r) => r.holderName == t.counterparty)
          .firstOrNull;
      r == null
          ? openTransferBank(context)
          : openTransferBank(
              context,
              recipient: r,
              amount: t.amount,
              message: t.message,
            );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final color = statusColor(tk, t.status);
        final source = t.sourceId == null
            ? null
            : store.sources.where((s) => s.id == t.sourceId).firstOrNull;
        final linked = t.linkedTxId == null ? null : store.tx(t.linkedTxId!);
        final tooOld = DateTime.now().difference(t.createdAt).inDays > 60;
        final eta = t.createdAt.add(
          Duration(minutes: t.pendingReason == 'biller_settling' ? 120 : 30),
        );

        Widget step(
          IconData icon,
          Color c,
          String title,
          String sub, {
          VoidCallback? onTap,
        }) => Row2(
          leading: Icon(icon, size: 22, color: c),
          title: title,
          subtitle: sub,
          onTap: onTap,
        );

        return AppPage(
          title: 'Chi tiết giao dịch',
          large: false,
          children: [
            WCard(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(inset, 24, inset, 20),
                  child: Column(
                    children: [
                      IconDisc(_statusIcon(t.status), color: color, size: 56),
                      const SizedBox(height: 10),
                      Text(
                        statusLabel[t.status]!,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _amount(t),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                            color: tk.fg,
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${typeLabel[t.type]} · ${t.counterparty}',
                        textAlign: TextAlign.center,
                        style: subStyle(tk),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SectionHeader('Trạng thái'),
            WCard(
              indent: inset + 22 + 12,
              children: [
                step(
                  CupertinoIcons.checkmark_circle_fill,
                  tk.muted,
                  'Đã tạo',
                  _when(t.createdAt),
                ),
                if (t.status == TxStatus.pending)
                  step(
                    CupertinoIcons.clock_fill,
                    tk.warn,
                    'Đang xử lý · dự kiến xong trước ${hhmm(eta)}',
                    'Nếu không thành công, tiền và phí (nếu có) sẽ tự hoàn về ví.',
                  ),
                if (t.status == TxStatus.success ||
                    t.status == TxStatus.refunded)
                  step(
                    CupertinoIcons.checkmark_circle_fill,
                    tk.positive,
                    'Thành công',
                    _when(t.updatedAt),
                  ),
                if (t.status == TxStatus.failed) ...[
                  step(
                    CupertinoIcons.xmark_circle_fill,
                    tk.danger,
                    'Không thành công',
                    failureLabel[t.failureReason] ?? 'Giao dịch không hoàn tất',
                  ),
                  step(
                    CupertinoIcons.arrow_uturn_left_circle_fill,
                    tk.positive,
                    'Tiền đã hoàn về ví lúc ${hhmm(t.updatedAt)}',
                    ddmmyyyy(t.updatedAt),
                  ),
                ],
                if (t.status == TxStatus.refunded && linked != null)
                  step(
                    CupertinoIcons.arrow_uturn_left_circle_fill,
                    tk.accent,
                    'Đã hoàn tiền',
                    'Xem giao dịch hoàn tiền · ${_when(linked.createdAt)}',
                    onTap: () => openTxDetail(context, linked),
                  ),
                if (t.type == TxType.refund && linked != null)
                  step(
                    CupertinoIcons.doc_text,
                    tk.accent,
                    'Giao dịch gốc',
                    '${typeLabel[linked.type]} · ${_when(linked.createdAt)}',
                    onTap: () => openTxDetail(context, linked),
                  ),
              ],
            ),
            const SectionHeader('Thông tin'),
            WCard(
              indent: inset,
              children: [
                ..._keyRows(t),
                if (source != null || !t.isIn)
                  DetailRow('Nguồn tiền', source?.label ?? 'Ví'),
                if (t.authMethod != null)
                  DetailRow('Xác thực bằng', _authLabel[t.authMethod]!),
                DetailRow('Mã giao dịch', t.id),
                DetailRow('Thời gian', _when(t.createdAt)),
              ],
            ),
            const SizedBox(height: 24),
            WCard(
              children: [
                Row2(
                  leading: const IconDisc(CupertinoIcons.doc_plaintext),
                  title: 'Biên lai',
                  onTap: () => push(context, _Receipt(t)),
                ),
                if (t.type == TxType.p2pOut || t.type == TxType.bankTransfer)
                  Row2(
                    leading: const IconDisc(CupertinoIcons.arrow_2_circlepath),
                    title: 'Chuyển lại',
                    onTap: () => _sendAgain(context),
                  ),
                Row2(
                  leading: IconDisc(
                    CupertinoIcons.chat_bubble_2,
                    color: tooOld ? tk.muted : null,
                  ),
                  title: 'Liên hệ hỗ trợ',
                  subtitle: tooOld
                      ? 'Chỉ gửi được yêu cầu hỗ trợ trong 60 ngày kể từ ngày giao dịch.'
                      : null,
                  onTap: tooOld ? null : () => openSupportNew(context, tx: t),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ── Receipt ────────────────────────────────────────

class _Receipt extends StatelessWidget {
  const _Receipt(this.t);
  final Tx t;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final color = statusColor(tk, t.status);
    return AppPage(
      title: 'Biên lai',
      large: false,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrimaryButton(
            'Chia sẻ',
            onPressed: () => confirmDialog(
              context,
              title: 'Chia sẻ biên lai',
              body: 'Bản mẫu: bảng chia sẻ của iPhone sẽ mở ở đây.',
            ),
          ),
          const SizedBox(height: 8),
          SecondaryButton(
            'Lưu ảnh',
            onPressed: () =>
                confirmDialog(context, title: 'Đã lưu biên lai vào Ảnh'),
          ),
        ],
      ),
      children: [
        WCard(
          indent: inset,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(inset, 24, inset, 20),
              child: Column(
                children: [
                  Text(
                    'Wallet',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: tk.accent,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_statusIcon(t.status), size: 18, color: color),
                      const SizedBox(width: 6),
                      Text(
                        statusLabel[t.status]!,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _amount(t),
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.6,
                        color: tk.fg,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ..._keyRows(t),
            DetailRow('Mã giao dịch', t.id),
            DetailRow('Thời gian', _when(t.createdAt)),
          ],
        ),
      ],
    );
  }
}
