import 'package:cupertino_ui/cupertino_ui.dart';

import '../flow.dart';
import '../store.dart';
import '../ui.dart';

// Area A: Nạp tiền, Rút tiền (sitemap: topup, withdraw). Both go only to/from the customer's own sources.
void openTopup(BuildContext context) =>
    push(context, _ownSourceStep(TxType.topup));
void openWithdraw(BuildContext context) =>
    push(context, _ownSourceStep(TxType.withdraw));

/// Amount + source; fees, free slots, min amount and auth are handled by AmountStep and ConfirmPage.
Widget _ownSourceStep(TxType type) {
  final topup = type == TxType.topup;
  return AmountStep(
    title: topup ? 'Nạp tiền' : 'Rút tiền',
    type: type,
    showSource: true,
    header: WCard(
      children: [
        Row2(
          leading: IconDisc(txIcon(type)),
          title: topup ? 'Nạp vào ví' : 'Rút từ ví',
          subtitle: 'Ví ${store.walletNumber}',
        ),
      ],
    ),
    onNext: (context, amount, _, source) {
      if (source == null) return; // the gate guarantees a linked source
      push(
        context,
        ConfirmPage(
          Draft(
            type: type,
            amount: amount,
            counterparty: source.bankName,
            counterpartyDetail:
                '${source.isCard ? 'Thẻ' : 'TK'} •••• ${source.last4}',
            sourceId: source.id,
          ),
        ),
      );
    },
  );
}
