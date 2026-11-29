import 'package:flutter_test/flutter_test.dart';
import 'package:wallet/rules.dart';
import 'package:wallet/store.dart';

Tx tx(TxType type, int amount, DateTime at,
        {TxStatus status = TxStatus.success, AuthMethod? auth = AuthMethod.pin, bool essential = false}) =>
    Tx(id: 'x', type: type, status: status, amount: amount, counterparty: 'x', createdAt: at, authMethod: auth, essential: essential);

void main() {
  final now = DateTime(2026, 11, 29, 15);

  test('fee: free while slots remain, then 0,5% half-up, min 1.000', () {
    expect(feeFor(TxType.bankTransfer, 3000000, 1), 0);
    expect(feeFor(TxType.bankTransfer, 3000000, 0), 15000);
    expect(feeFor(TxType.withdraw, 100000, 0), 1000); // 500 -> min
    expect(feeFor(TxType.withdraw, 1100000, 0), 6000); // 5.500 half-up
    expect(feeFor(TxType.p2pOut, 3000000, 0), 0);
    expect(feeFor(TxType.qrMerchant, 3000000, 0), 0);
  });

  test('free slots: failed ones do not consume', () {
    final txs = [
      for (var i = 0; i < 3; i++) tx(TxType.bankTransfer, 1000, now),
      tx(TxType.withdraw, 1000, now, status: TxStatus.failed),
      tx(TxType.withdraw, 1000, DateTime(2026, 10, 3)),
    ];
    expect(freeSlotsLeftOf(txs, now), 2);
  });

  test('limits: general vs essential, failed excluded, topup not counted', () {
    final txs = [
      tx(TxType.p2pOut, 1000000, now),
      tx(TxType.qrMerchant, 500000, now),
      tx(TxType.bankTransfer, 2000000, now, status: TxStatus.failed),
      tx(TxType.bankTransfer, 2000000, now, status: TxStatus.pending),
      tx(TxType.topup, 9000000, now),
      tx(TxType.bill, 800000, now, essential: true),
    ];
    expect(monthUsage(txs, now, essential: false), 3500000);
    expect(monthUsage(txs, now, essential: true), 800000);
    expect(remainingFor(TxType.topup, txs, now), isNull);
    expect(remainingFor(TxType.p2pOut, txs, now), generalMonthlyLimit - 3500000);
  });

  test('step-up: thresholds and day counter reset after face match', () {
    expect(requiredAuth(TxType.p2pOut, 10000000, 0), AuthMethod.pin);
    expect(requiredAuth(TxType.p2pOut, 10000001, 0), AuthMethod.faceMatch);
    expect(requiredAuth(TxType.topup, 5000000, 16000000), AuthMethod.faceMatch);
    expect(requiredAuth(TxType.qrMerchant, 100000000, 99000000), AuthMethod.pin);
    expect(requiredAuth(TxType.bill, 100000001, 0), AuthMethod.faceMatch);

    final txs = [
      tx(TxType.p2pOut, 8000000, now.subtract(const Duration(hours: 3))),
      tx(TxType.topup, 15000000, now.subtract(const Duration(hours: 2)), auth: AuthMethod.faceMatch),
      tx(TxType.withdraw, 4000000, now.subtract(const Duration(hours: 1))),
      tx(TxType.qrMerchant, 50000, now),
      tx(TxType.p2pIn, 900000, now, auth: null),
    ];
    expect(dayCounterOf(txs, now), 4000000);
  });

  test('gates: first match wins', () {
    expect(gateFor(kyc: KycStatus.unverified, walletStatus: WalletStatus.locked, hasSource: false), Gate.unverified);
    expect(gateFor(kyc: KycStatus.idExpired, walletStatus: WalletStatus.active, hasSource: true), Gate.suspended);
    expect(gateFor(kyc: KycStatus.verified, walletStatus: WalletStatus.active, hasSource: false), Gate.noSource);
    expect(gateFor(kyc: KycStatus.idExpiring, walletStatus: WalletStatus.active, hasSource: true), isNull);
  });

  test('seeded store: available = balance − pending, edge cases present', () {
    final s = Store(now: now);
    expect(s.pendingOut, 1200000 + 286000);
    expect(s.available, s.balance - s.pendingOut);
    expect(s.txs.any((t) => t.status == TxStatus.failed), isTrue);
    expect(s.txs.any((t) => t.status == TxStatus.refunded && t.linkedTxId != null), isTrue);
    expect(s.txs.length, greaterThan(200));
    expect(s.unread, 8);
  });

  test('commit: bank transfer goes pending, wallet transfer succeeds and moves balance', () {
    final s = Store(now: now);
    final before = s.balance;
    final p2p = s.commit(Draft(type: TxType.p2pOut, amount: 100000, counterparty: 'Mẹ'), AuthMethod.pin, now: now);
    expect(p2p.status, TxStatus.success);
    expect(s.balance, before - 100000);
    final bank = s.commit(Draft(type: TxType.bankTransfer, amount: 500000, counterparty: 'X'), AuthMethod.pin, now: now);
    expect(bank.status, TxStatus.pending);
    expect(s.balance, before - 100000);
    expect(s.pendingOut, 1200000 + 286000 + 500000 + bank.fee);
  });
}
