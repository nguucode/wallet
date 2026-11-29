import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../flow.dart';
import '../format.dart';
import '../rules.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'history.dart';

// Area B: Hóa đơn, Thêm hóa đơn, Chi tiết hóa đơn.
void openBills(BuildContext context) => push(context, const _BillsPage());
void openBillNew(BuildContext context) => push(context, const _BillNewPage());
void openBill(BuildContext context, Bill bill) =>
    push(context, _BillPage(bill));

/// A due bill past its date shows as overdue even before the store flips it.
BillStatus billStatusOf(Bill b, [DateTime? now]) {
  final n = now ?? DateTime.now();
  return b.status == BillStatus.due &&
          b.dueDate.isBefore(DateTime(n.year, n.month, n.day))
      ? BillStatus.overdue
      : b.status;
}

const billStatusLabel = {
  BillStatus.due: 'Đến hạn',
  BillStatus.overdue: 'Quá hạn',
  BillStatus.settling: 'Đang xử lý',
  BillStatus.paid: 'Đã thanh toán',
};

Color billStatusColor(Tokens tk, BillStatus s) => switch (s) {
  BillStatus.due || BillStatus.settling => tk.warn,
  BillStatus.overdue => tk.danger,
  BillStatus.paid => tk.positive,
};

Future<void> _gated(BuildContext context, VoidCallback open) async {
  if (await passGate(context) && context.mounted) open();
}

// ── Hóa đơn ─────────────────────────────────────────

class _BillsPage extends StatelessWidget {
  const _BillsPage();
  @override
  Widget build(BuildContext context) => Watch(
    builder: (context) {
      final tk = Tokens.of(context);
      final now = DateTime.now();
      List<Bill> where(Set<BillStatus> s) =>
          store.bills.where((b) => s.contains(billStatusOf(b, now))).toList()
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      final groups = [
        ('Cần thanh toán', where({BillStatus.overdue, BillStatus.due})),
        ('Đang xử lý', where({BillStatus.settling})),
        ('Đã thanh toán', where({BillStatus.paid})),
      ];
      return AppPage(
        title: 'Hóa đơn',
        bottom: PrimaryButton(
          'Thêm hóa đơn',
          onPressed: () => _gated(context, () => openBillNew(context)),
        ),
        children: [
          if (store.bills.isEmpty)
            const Note(
              'Chưa có hóa đơn nào. Thêm hóa đơn để theo dõi hạn và thanh toán từ ví.',
            ),
          for (final (title, bills) in groups)
            if (bills.isNotEmpty) ...[
              SectionHeader(title),
              WCard(children: [for (final b in bills) _BillRow(b, now: now)]),
            ],
          const SectionHeader('Nhà cung cấp'),
          Padding(
            padding: const EdgeInsets.fromLTRB(edge + inset, 0, edge, 8),
            child: Text('Điện', style: subStyle(tk)),
          ),
          WCard(
            children: [
              for (final b in store.billers)
                Row2(
                  leading: const IconDisc(CupertinoIcons.bolt_fill),
                  title: b.name,
                  onTap: () => _gated(
                    context,
                    () => push(context, _BillNewPage(biller: b)),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

class _BillRow extends StatelessWidget {
  const _BillRow(this.b, {required this.now});
  final Bill b;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final s = billStatusOf(b, now);
    return Row2(
      leading: IconDisc(
        CupertinoIcons.bolt_fill,
        color: billStatusColor(tk, s),
      ),
      title: b.biller.name,
      subtitle: '${billStatusLabel[s]} · Hạn ${ddmmyyyy(b.dueDate)}',
      subtitleColor: billStatusColor(tk, s),
      onTap: () => openBill(context, b),
      trailing: Text(
        vnd(b.amount),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: tk.fg,
          fontFeatures: tabular,
        ),
      ),
    );
  }
}

// ── Thêm hóa đơn ────────────────────────────────────

class _BillNewPage extends StatefulWidget {
  const _BillNewPage({this.biller});
  final Biller? biller;
  @override
  State<_BillNewPage> createState() => _BillNewPageState();
}

class _BillNewPageState extends State<_BillNewPage> {
  late Biller? _biller = widget.biller;
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;
  int? _amount; // set when the lookup found a bill

  String get _value => _code.text.trim().toUpperCase();
  bool get _valid => RegExp(r'^[A-Z0-9]{8,13}$').hasMatch(_value);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (store.bills.any(
        (b) => b.biller == _biller && b.customerCode == _value,
      )) {
        _error = 'Hóa đơn này đã có trong danh sách của bạn.';
      } else if (_value == 'PD00000000') {
        _error = 'Không tìm thấy hóa đơn với mã khách hàng này. Kiểm tra lại mã trên hóa đơn giấy.';
      } else {
        _amount = 450000 + Random().nextInt(950) * 1000;
      }
    });
  }

  void _save() {
    final saved = store.addBill(
      _biller!,
      _value,
      DateTime.now(),
      amount: _amount!,
    );
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(builder: (_) => _BillPage(saved)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    final now = DateTime.now();
    final biller = _biller;
    return AppPage(
      title: 'Thêm hóa đơn',
      large: false,
      bottom: biller == null
          ? null
          : _amount != null
          ? PrimaryButton('Lưu hóa đơn', onPressed: _save)
          : PrimaryButton(
              _loading ? 'Đang tra cứu…' : 'Tra cứu',
              onPressed: _valid && !_loading ? _lookup : null,
            ),
      children: [
        if (biller == null) ...[
          const SectionHeader('Chọn nhà cung cấp'),
          Padding(
            padding: const EdgeInsets.fromLTRB(edge + inset, 0, edge, 8),
            child: Text('Điện', style: subStyle(tk)),
          ),
          WCard(
            children: [
              for (final b in store.billers)
                Row2(
                  leading: const IconDisc(CupertinoIcons.bolt_fill),
                  title: b.name,
                  onTap: () => setState(() => _biller = b),
                ),
            ],
          ),
        ] else ...[
          WCard(
            children: [
              Row2(
                leading: const IconDisc(CupertinoIcons.bolt_fill),
                title: biller.name,
                subtitle: 'Điện',
                trailing: widget.biller == null
                    ? CupertinoButton(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        onPressed: () => setState(() {
                          _biller = null;
                          _amount = null;
                          _error = null;
                        }),
                        child: const Text(
                          'Đổi',
                          style: TextStyle(fontSize: 15),
                        ),
                      )
                    : null,
              ),
            ],
          ),
          const SectionHeader('Mã khách hàng'),
          WCard(
            children: [
              Field(
                controller: _code,
                placeholder: 'Ví dụ PD12345678',
                autofocus: true,
                maxLength: 13,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                ],
                onChanged: (_) => setState(() {
                  _amount = null;
                  _error = null;
                }),
              ),
            ],
          ),
          if (_error != null)
            Note(_error!, color: tk.danger)
          else
            const Note('8–13 chữ cái hoặc chữ số, in trên hóa đơn tiền điện.'),
          if (_amount != null) ...[
            const SectionHeader('Hóa đơn'),
            WCard(
              indent: inset,
              children: [
                DetailRow('Chủ hộ', store.name.toUpperCase()),
                DetailRow('Kỳ', 'Kỳ tháng ${now.month}/${now.year}'),
                DetailRow(
                  'Hạn thanh toán',
                  ddmmyyyy(now.add(const Duration(days: 9))),
                ),
                DetailRow('Số tiền', vnd(_amount!), strong: true),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

// ── Chi tiết hóa đơn ────────────────────────────────

class _BillPage extends StatelessWidget {
  const _BillPage(this.bill);
  final Bill bill;

  /// rules.md "Bills": the amount is fixed, so balance and essential limit are checked on this view.
  String? _blocked(DateTime now) {
    if (bill.amount > store.available) {
      return 'Số dư khả dụng không đủ (${vnd(store.available)}). Nạp tiền vào ví để thanh toán.';
    }
    final room = remainingFor(TxType.bill, store.txs, now, essential: true)!;
    if (bill.amount > room) {
      return 'Vượt hạn mức thiết yếu tháng này. Còn lại ${vnd(room < 0 ? 0 : room)}.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Watch(
    builder: (context) {
      final tk = Tokens.of(context);
      final now = DateTime.now();
      final s = billStatusOf(bill, now);
      final open = s == BillStatus.due || s == BillStatus.overdue;
      final blocked = open ? _blocked(now) : null;
      final tx = bill.txId == null ? null : store.tx(bill.txId!);
      final days = DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day,
      ).difference(DateTime(now.year, now.month, now.day)).inDays;
      return AppPage(
        title: 'Chi tiết hóa đơn',
        large: false,
        bottom: open
            ? PrimaryButton(
                'Thanh toán',
                onPressed: blocked == null ? () => _pay(context) : null,
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(edge, 8, edge, 20),
            child: Column(
              children: [
                Text(bill.biller.name, style: subStyle(tk)),
                const SizedBox(height: 4),
                Text(
                  vnd(bill.amount),
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: tk.fg,
                    fontFeatures: tabular,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  billStatusLabel[s]!,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: billStatusColor(tk, s),
                  ),
                ),
              ],
            ),
          ),
          WCard(
            indent: inset,
            children: [
              DetailRow('Nhà cung cấp', bill.biller.name),
              DetailRow('Mã khách hàng', bill.customerCode),
              DetailRow('Chủ hộ', bill.holderName),
              DetailRow('Kỳ', bill.period),
              DetailRow(
                'Hạn thanh toán',
                open
                    ? '${ddmmyyyy(bill.dueDate)} · ${days < 0
                          ? 'quá ${-days} ngày'
                          : days == 0
                          ? 'hôm nay'
                          : 'còn $days ngày'}'
                    : ddmmyyyy(bill.dueDate),
                valueColor: open ? billStatusColor(tk, s) : null,
              ),
              DetailRow(
                'Trạng thái',
                billStatusLabel[s]!,
                valueColor: billStatusColor(tk, s),
              ),
            ],
          ),
          if (open)
            blocked != null
                ? Note(blocked, color: tk.danger)
                : Note(
                    'Thanh toán từ Ví · Số dư khả dụng ${vnd(store.available)}',
                  ),
          if (s == BillStatus.settling)
            const Note(
              'Nhà cung cấp đang xác nhận thanh toán. Nếu không thành công, tiền tự hoàn về ví.',
            ),
          if (tx != null) ...[
            const SectionHeader('Giao dịch'),
            WCard(
              children: [
                Row2(
                  leading: IconDisc(txIcon(tx.type)),
                  title: statusLabel[tx.status]!,
                  subtitle:
                      '${tx.id} · ${hhmm(tx.createdAt)} ${ddmmyyyy(tx.createdAt)}',
                  onTap: () => openTxDetail(context, tx),
                ),
              ],
            ),
          ],
        ],
      );
    },
  );

  Future<void> _pay(BuildContext context) async {
    if (!await passGate(context) || !context.mounted) return;
    await push(
      context,
      ConfirmPage(
        Draft(
          type: TxType.bill,
          amount: bill.amount,
          counterparty: bill.biller.name,
          counterpartyDetail: bill.customerCode,
          billId: bill.id,
        ),
        extra: [
          DetailRow('Chủ hộ', bill.holderName),
          DetailRow('Kỳ', bill.period),
        ],
      ),
    );
  }
}
