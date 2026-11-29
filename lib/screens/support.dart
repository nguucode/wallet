import 'package:cupertino_ui/cupertino_ui.dart';

import '../format.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';

// Area C: Trợ giúp, Liên hệ hỗ trợ.
void openSupport(BuildContext context) => push(context, const _Support());

/// Flow reason → (wrong-recipient explanation) → details → sent. "Xong" returns to where it was opened.
void openSupportNew(BuildContext context, {Tx? tx}) =>
    push(context, _Reason(tx: tx, origin: ModalRoute.of(context)));

// Answers follow spec/ia/rules.md (fees, limits, step-up, history and support).
const _faq = [
  (
    'Vì sao giao dịch chuyển đến ngân hàng đang xử lý?',
    'Ngân hàng nhận đang xử lý, thường xong trong 30 phút. Số tiền được giữ khỏi số dư khả dụng. '
        'Nếu không thành công, tiền và phí (nếu có) tự hoàn về ví.',
  ),
  (
    'Khi nào tôi nhận được tiền hoàn?',
    'Giao dịch không thành công được hoàn về ví ngay khi có kết quả. Khi cửa hàng hoặc nhà cung cấp hoàn tiền, '
        'ví tạo một giao dịch Hoàn tiền riêng, liên kết với giao dịch gốc trong Lịch sử.',
  ),
  (
    'Hạn mức của ví là bao nhiêu?',
    'Hạn mức chung 100.000.000 ₫ mỗi tháng cho chuyển tiền, thanh toán và hóa đơn. Hóa đơn thiết yếu như tiền điện '
        'có hạn mức riêng 300.000.000 ₫ mỗi tháng. Nạp tiền, rút tiền và tiền nhận vào không tính vào hạn mức.',
  ),
  (
    'Phí rút tiền và chuyển đến ngân hàng là bao nhiêu?',
    '5 lượt đầu mỗi tháng miễn phí, dùng chung cho rút tiền và chuyển đến ngân hàng. Sau đó phí 0,5%, làm tròn đến '
        '1.000 ₫, tối thiểu 1.000 ₫. Nạp tiền, chuyển đến ví, thanh toán và hóa đơn miễn phí. '
        'Giao dịch không thành công được hoàn phí và không tính lượt.',
  ),
  (
    'Tôi nhập sai mã PIN nhiều lần thì sao?',
    'Sau 5 lần nhập sai, ví tạm khóa nhập mã PIN trong 30 phút. Sau đó bạn có thể thử lại, hoặc đổi mã PIN trong '
        'Tôi > Bảo mật. Wallet không bao giờ hỏi mã PIN qua điện thoại hay tin nhắn.',
  ),
  (
    'Làm sao để liên kết ngân hàng?',
    'Vào Tôi > Nguồn tiền > Liên kết ngân hàng, chọn ngân hàng, nhập số tài khoản rồi xác nhận trong ứng dụng ngân hàng. '
        'Chỉ liên kết được tài khoản hoặc thẻ ghi nợ nội địa đứng tên bạn.',
  ),
  (
    'CCCD của tôi sắp hết hạn thì sao?',
    'Ví nhắc bạn 30 ngày trước ngày hết hạn. Khi CCCD đã hết hạn, ví tạm ngừng giao dịch cho tới khi bạn cập nhật. '
        'Số dư vẫn an toàn và bạn vẫn xem được Lịch sử.',
  ),
  (
    'Tôi chuyển nhầm người nhận, phải làm gì?',
    'Ví không thể tự hủy một giao dịch đã hoàn tất. Hãy nhắn người nhận để nhờ chuyển lại. Nếu không liên lạc được, '
        'mở giao dịch trong Lịch sử và chọn Liên hệ hỗ trợ (trong vòng 60 ngày).',
  ),
];

class _Support extends StatefulWidget {
  const _Support();
  @override
  State<_Support> createState() => _SupportState();
}

class _SupportState extends State<_Support> {
  final _open = <int>{};

  @override
  Widget build(BuildContext context) {
    return Watch(
      builder: (context) {
        final tk = Tokens.of(context);
        final requests = [...store.supportRequests]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return AppPage(
          title: 'Trợ giúp',
          bottom: PrimaryButton(
            'Liên hệ hỗ trợ',
            onPressed: () => openSupportNew(context),
          ),
          children: [
            const SectionHeader('Câu hỏi thường gặp'),
            WCard(
              indent: inset,
              children: [
                for (var i = 0; i < _faq.length; i++)
                  Semantics(
                    expanded: _open.contains(i),
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      onPressed: () => setState(
                        () =>
                            _open.contains(i) ? _open.remove(i) : _open.add(i),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: inset,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _faq[i].$1,
                                    style: titleStyle(tk),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  _open.contains(i)
                                      ? CupertinoIcons.chevron_up
                                      : CupertinoIcons.chevron_down,
                                  size: 16,
                                  color: tk.muted,
                                ),
                              ],
                            ),
                            if (_open.contains(i)) ...[
                              const SizedBox(height: 6),
                              Text(_faq[i].$2, style: subStyle(tk)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SectionHeader('Yêu cầu của tôi'),
            if (requests.isEmpty)
              WCard(
                children: [
                  Pad(
                    child: Text(
                      'Bạn chưa gửi yêu cầu hỗ trợ nào.',
                      style: subStyle(tk),
                    ),
                  ),
                ],
              )
            else
              WCard(
                indent: inset,
                children: [
                  for (final r in requests)
                    Row2(
                      title: supportReasonLabel[r.reason]!,
                      subtitle: '${r.id} · ${ddmmyyyy(r.createdAt)}',
                      trailing: Text(
                        r.resolved ? 'Đã xử lý' : 'Đã tiếp nhận',
                        style: TextStyle(
                          fontSize: 15,
                          color: r.resolved ? tk.positive : tk.muted,
                        ),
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

/// The prefilled transaction: ID, amount, time (rules.md#history-and-support).
class _TxSummary extends StatelessWidget {
  const _TxSummary(this.t);
  final Tx t;
  @override
  Widget build(BuildContext context) => WCard(
    indent: inset,
    children: [
      DetailRow('Giao dịch', '${typeLabel[t.type]} · ${t.counterparty}'),
      DetailRow('Mã giao dịch', t.id),
      DetailRow('Số tiền', vnd(t.isIn ? t.amount : -t.amount, sign: true)),
      DetailRow('Thời gian', '${hhmm(t.createdAt)} · ${ddmmyyyy(t.createdAt)}'),
    ],
  );
}

class _Reason extends StatelessWidget {
  const _Reason({this.tx, this.origin});
  final Tx? tx;
  final Route<dynamic>? origin;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Liên hệ hỗ trợ',
    large: false,
    children: [
      if (tx != null) ...[const SizedBox(height: 8), _TxSummary(tx!)],
      const SectionHeader('Bạn cần hỗ trợ về vấn đề gì?'),
      WCard(
        indent: inset,
        children: [
          for (final e in supportReasonLabel.entries)
            Row2(
              title: e.value,
              onTap: () => push(
                context,
                e.key == SupportReason.wrongRecipient &&
                        tx?.type == TxType.p2pOut
                    ? _WrongRecipient(tx: tx!, origin: origin)
                    : _Details(reason: e.key, tx: tx, origin: origin),
              ),
            ),
        ],
      ),
    ],
  );
}

/// rules.md: the wallet cannot reverse a completed wallet transfer; suggest asking the recipient first.
class _WrongRecipient extends StatelessWidget {
  const _WrongRecipient({required this.tx, this.origin});
  final Tx tx;
  final Route<dynamic>? origin;
  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return AppPage(
      title: 'Chuyển nhầm người nhận',
      large: false,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrimaryButton(
            'Nhắn người nhận',
            onPressed: () => confirmDialog(
              context,
              title: 'Nhắn ${tx.counterparty}',
              body: 'Bản mẫu: cuộc trò chuyện với người nhận sẽ mở ở đây.',
            ),
          ),
          const SizedBox(height: 8),
          SecondaryButton(
            'Vẫn gửi yêu cầu',
            onPressed: () => push(
              context,
              _Details(
                reason: SupportReason.wrongRecipient,
                tx: tx,
                origin: origin,
              ),
            ),
          ),
        ],
      ),
      children: [
        const SizedBox(height: 8),
        WCard(
          children: [
            Pad(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconDisc(
                        CupertinoIcons.exclamationmark_triangle_fill,
                        color: tk.warn,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Ví không thể hủy giao dịch đã hoàn tất',
                          style: titleStyle(tk),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tiền đã vào ví của ${tx.counterparty}. Cách nhanh nhất là nhắn người nhận và nhờ chuyển lại. '
                    'Nếu không liên lạc được, bạn vẫn có thể gửi yêu cầu hỗ trợ; chúng tôi sẽ liên hệ người nhận, '
                    'nhưng không thể tự trừ tiền của họ.',
                    style: subStyle(tk),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _TxSummary(tx),
      ],
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({required this.reason, this.tx, this.origin});
  final SupportReason reason;
  final Tx? tx;
  final Route<dynamic>? origin;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final r = store.openSupport(
      widget.reason,
      _text.text.trim(),
      txId: widget.tx?.id,
    );
    Navigator.of(context, rootNavigator: true).pushReplacement(
      CupertinoPageRoute(
        builder: (_) => _Sent(request: r, origin: widget.origin),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return AppPage(
      title: 'Mô tả vấn đề',
      large: false,
      bottom: ListenableBuilder(
        listenable: _text,
        builder: (_, _) => PrimaryButton(
          'Gửi yêu cầu',
          onPressed: _text.text.trim().length >= 10 ? _send : null,
        ),
      ),
      children: [
        const SizedBox(height: 8),
        WCard(
          indent: inset,
          children: [
            DetailRow('Vấn đề', supportReasonLabel[widget.reason]!),
            if (widget.tx != null) DetailRow('Mã giao dịch', widget.tx!.id),
          ],
        ),
        const SizedBox(height: 12),
        WCard(
          children: [
            CupertinoTextField(
              controller: _text,
              autofocus: true,
              minLines: 5,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              placeholder: 'Kể lại điều đã xảy ra',
              padding: const EdgeInsets.all(inset),
              style: bodyStyle(tk),
              decoration: null,
            ),
          ],
        ),
        const Note('Tối thiểu 10 ký tự. Không ghi mã PIN hay mã OTP.'),
      ],
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent({required this.request, this.origin});
  final SupportRequest request;
  final Route<dynamic>? origin;

  void _done(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).popUntil((r) => origin == null ? r.isFirst : r == origin || r.isFirst);

  @override
  Widget build(BuildContext context) {
    final tk = Tokens.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _done(context);
      },
      child: AppPage(
        title: 'Liên hệ hỗ trợ',
        large: false,
        leading: const SizedBox(),
        bottom: PrimaryButton('Xong', onPressed: () => _done(context)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(edge, 32, edge, 0),
            child: Column(
              children: [
                IconDisc(
                  CupertinoIcons.checkmark_alt,
                  color: tk.positive,
                  size: 72,
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    'Đã gửi yêu cầu hỗ trợ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: tk.fg,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Thời gian xử lý tối đa 30 ngày làm việc. Kết quả sẽ gửi tới bạn trong Thông báo.',
                  textAlign: TextAlign.center,
                  style: subStyle(tk),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          WCard(
            indent: inset,
            children: [
              DetailRow('Mã yêu cầu', request.id, strong: true),
              DetailRow('Vấn đề', supportReasonLabel[request.reason]!),
              if (request.txId != null)
                DetailRow('Mã giao dịch', request.txId!),
              DetailRow('Ngày gửi', ddmmyyyy(request.createdAt)),
            ],
          ),
        ],
      ),
    );
  }
}
