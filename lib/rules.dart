import 'store.dart';

/// Pure business rules from spec/ia/rules.md. No Flutter, no store state.

const generalMonthlyLimit = 100000000;
const essentialMonthlyLimit = 300000000;
const pinMaxPerTx = 10000000;
const pinMaxPerDay = 20000000;
const merchantFaceThreshold = 100000000;
const bankMaxPerTx = 499999999;
const freeSlotsPerMonth = 5;
const pinMaxAttempts = 5;
const faceMaxAttempts = 3;

/// Minimum amount for a money action (10.000 ₫ for top up and withdraw, else 1.000 ₫).
int minAmount(TxType t) =>
    t == TxType.topup || t == TxType.withdraw ? 10000 : 1000;

// ── Gates ─────────────────────────────────────────
enum Gate { unverified, verifying, suspended, locked, noSource }

Gate? gateFor({
  required KycStatus kyc,
  required WalletStatus walletStatus,
  required bool hasSource,
}) {
  if (kyc == KycStatus.unverified) return Gate.unverified;
  if (kyc == KycStatus.verifying) return Gate.verifying;
  if (walletStatus == WalletStatus.suspended || kyc == KycStatus.idExpired) {
    return Gate.suspended;
  }
  if (walletStatus == WalletStatus.locked) return Gate.locked;
  if (!hasSource) return Gate.noSource;
  return null;
}

const gateText = {
  Gate.unverified: (
    'Ví chưa được xác thực sinh trắc học',
    'Xác thực để bắt đầu nạp, chuyển và thanh toán.',
    'Xác thực ngay',
  ),
  Gate.verifying: (
    'Ví đang được kiểm tra',
    'Đang kiểm tra giấy tờ, thường xong trong 24 giờ.',
    null,
  ),
  Gate.suspended: (
    'Giấy tờ tùy thân đã hết hạn',
    'Ví tạm ngừng giao dịch cho tới khi bạn cập nhật CCCD.',
    null,
  ),
  Gate.locked: ('Ví đang tạm khóa', 'Mọi giao dịch tiền đang dừng.', null),
  Gate.noSource: (
    'Cần liên kết ngân hàng chính chủ',
    'Liên kết một tài khoản ngân hàng đứng tên bạn trước khi dùng ví.',
    'Liên kết ngân hàng',
  ),
};

// ── Fees ──────────────────────────────────────────
bool usesFreeSlot(TxType t) => t == TxType.withdraw || t == TxType.bankTransfer;

/// Withdraw and bank transfer: free while slots remain, then 0,5% half-up to 1.000 ₫, min 1.000 ₫.
int feeFor(TxType t, int amount, int freeSlotsLeft) {
  if (!usesFreeSlot(t) || freeSlotsLeft > 0) return 0;
  final fee = ((amount * 5 / 1000) / 1000).round() * 1000;
  return fee < 1000 ? 1000 : fee;
}

int freeSlotsLeftOf(Iterable<Tx> txs, DateTime now) {
  final used = txs
      .where(
        (t) =>
            usesFreeSlot(t.type) &&
            t.status != TxStatus.failed &&
            _sameMonth(t.createdAt, now),
      )
      .length;
  return (freeSlotsPerMonth - used).clamp(0, freeSlotsPerMonth);
}

// ── Limits ────────────────────────────────────────
bool countsGeneral(Tx t) =>
    t.type == TxType.bankTransfer ||
    t.type == TxType.p2pOut ||
    t.type == TxType.qrMerchant ||
    (t.type == TxType.bill && !t.essential);

int monthUsage(Iterable<Tx> txs, DateTime now, {required bool essential}) => txs
    .where(
      (t) =>
          t.status != TxStatus.failed &&
          _sameMonth(t.createdAt, now) &&
          (essential
              ? (t.type == TxType.bill && t.essential)
              : countsGeneral(t)),
    )
    .fold(0, (s, t) => s + t.amount);

/// Remaining room for this type this month, or null when the type has no monthly limit.
int? remainingFor(
  TxType type,
  Iterable<Tx> txs,
  DateTime now, {
  bool essential = false,
}) {
  if (type == TxType.bill && essential) {
    return essentialMonthlyLimit - monthUsage(txs, now, essential: true);
  }
  final probe = Tx(
    id: '',
    type: type,
    status: TxStatus.success,
    amount: 0,
    counterparty: '',
    createdAt: now,
    essential: essential,
  );
  if (!countsGeneral(probe)) return null;
  return generalMonthlyLimit - monthUsage(txs, now, essential: false);
}

// ── Step-up ───────────────────────────────────────
bool _isTransferLike(TxType t) =>
    t == TxType.topup ||
    t == TxType.withdraw ||
    t == TxType.p2pOut ||
    t == TxType.bankTransfer;

/// Today's PIN/biometric-approved transfer-like total; resets after any face match and at midnight.
int dayCounterOf(Iterable<Tx> txs, DateTime now) {
  final today =
      txs
          .where(
            (t) => _sameDay(t.createdAt, now) && t.status != TxStatus.failed,
          )
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  var sum = 0;
  for (final t in today) {
    if (t.authMethod == AuthMethod.faceMatch) {
      sum = 0;
    } else if (_isTransferLike(t.type) && t.authMethod != null) {
      sum += t.amount;
    }
  }
  return sum;
}

/// rules.md#step-up. Returns pin (device biometric may stand in) or faceMatch.
AuthMethod requiredAuth(TxType type, int amount, int dayCounter) {
  if (type == TxType.qrMerchant || type == TxType.bill) {
    return amount > merchantFaceThreshold
        ? AuthMethod.faceMatch
        : AuthMethod.pin;
  }
  if (amount > pinMaxPerTx || dayCounter + amount > pinMaxPerDay) {
    return AuthMethod.faceMatch;
  }
  return AuthMethod.pin;
}

bool _sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;
bool _sameDay(DateTime a, DateTime b) => _sameMonth(a, b) && a.day == b.day;
