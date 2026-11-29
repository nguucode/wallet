import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'rules.dart';

/// In-memory wallet state for the prototype (spec/ia/object-model.md).
/// One signed-in customer; everything else is a counterparty.
/// shortcut: state resets on reload, no persistence; add storage if the demo needs it.

enum TxType {
  topup,
  withdraw,
  p2pOut,
  p2pIn,
  bankTransfer,
  qrMerchant,
  bill,
  refund,
}

enum TxStatus { success, pending, failed, refunded }

enum AuthMethod { pin, deviceBiometric, faceMatch }

enum KycStatus { unverified, verifying, verified, idExpiring, idExpired }

enum WalletStatus { active, suspended, locked }

enum NotificationKind {
  balanceChange,
  newDeviceLogin,
  idExpiring,
  billDue,
  security,
  supportUpdate,
}

enum BillStatus { due, overdue, paid, settling }

enum SupportReason {
  wrongRecipient,
  notReceived,
  chargedTwice,
  failedButDebited,
  other,
}

const typeLabel = {
  TxType.topup: 'Nạp tiền',
  TxType.withdraw: 'Rút tiền',
  TxType.p2pOut: 'Chuyển đến ví',
  TxType.p2pIn: 'Nhận tiền',
  TxType.bankTransfer: 'Chuyển đến ngân hàng',
  TxType.qrMerchant: 'Thanh toán',
  TxType.bill: 'Hóa đơn',
  TxType.refund: 'Hoàn tiền',
};

const statusLabel = {
  TxStatus.success: 'Thành công',
  TxStatus.pending: 'Đang xử lý',
  TxStatus.failed: 'Không thành công',
  TxStatus.refunded: 'Đã hoàn tiền',
};

const failureLabel = {
  'bank_declined': 'Ngân hàng từ chối giao dịch',
  'recipient_bank_rejected': 'Ngân hàng nhận từ chối',
  'timeout_reversed': 'Ngân hàng không phản hồi kịp',
  'biller_unavailable': 'Nhà cung cấp tạm gián đoạn',
  'merchant_cancelled': 'Cửa hàng đã hủy',
  'system_busy': 'Hệ thống đang bận',
};

const supportReasonLabel = {
  SupportReason.wrongRecipient: 'Chuyển nhầm người nhận',
  SupportReason.notReceived: 'Người nhận chưa nhận được tiền',
  SupportReason.chargedTwice: 'Bị trừ tiền hai lần',
  SupportReason.failedButDebited:
      'Giao dịch không thành công nhưng bị trừ tiền',
  SupportReason.other: 'Vấn đề khác',
};

class Tx {
  Tx({
    required this.id,
    required this.type,
    required this.status,
    required this.amount,
    this.fee = 0,
    required this.counterparty,
    this.counterpartyDetail = '',
    this.message = '',
    this.sourceId,
    this.authMethod,
    required this.createdAt,
    DateTime? updatedAt,
    this.failureReason,
    this.pendingReason,
    this.essential = false,
    this.linkedTxId,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final TxType type;
  TxStatus status;
  final int amount; // always positive; direction comes from type
  final int fee;
  final String counterparty; // name shown as the row title
  final String counterpartyDetail; // masked account, phone or category
  final String message;
  final String? sourceId;
  final AuthMethod? authMethod;
  final DateTime createdAt;
  DateTime updatedAt;
  String? failureReason;
  final String? pendingReason; // bank_processing | biller_settling
  final bool essential;
  String? linkedTxId; // refund <-> original

  bool get isIn =>
      type == TxType.topup || type == TxType.p2pIn || type == TxType.refund;

  /// Signed effect on the wallet as shown in lists.
  int get signed => isIn ? amount : -(amount + fee);
}

class Contact {
  const Contact(this.id, this.name, this.phone, {this.hasWallet = true});
  final String id, name, phone;
  final bool hasWallet;
  String get initials => initialsOf(name);
}

class FundingSource {
  FundingSource(
    this.id,
    this.bankName,
    this.last4, {
    this.isCard = false,
    this.isDefault = false,
  });
  final String id, bankName, last4;
  final bool isCard;
  bool isDefault;
  String get label => '$bankName · ${isCard ? 'Thẻ' : 'TK'} •••• $last4';
}

class BankRecipient {
  const BankRecipient(
    this.id,
    this.bankName,
    this.accountNumber,
    this.holderName,
  );
  final String id, bankName, accountNumber, holderName;
  String get masked =>
      '$bankName · •••• ${accountNumber.substring(accountNumber.length - 4)}';
}

class Merchant {
  const Merchant(this.id, this.name, this.category, {this.fixedAmount});
  final String id, name, category;
  final int? fixedAmount;
}

class Biller {
  const Biller(this.id, this.name);
  final String id, name;
}

class Bill {
  Bill({
    required this.id,
    required this.biller,
    required this.customerCode,
    required this.holderName,
    required this.period,
    required this.amount,
    required this.dueDate,
    required this.status,
    this.txId,
  });
  final String id, customerCode, holderName, period;
  final Biller biller;
  final int amount;
  final DateTime dueDate;
  BillStatus status;
  String? txId;
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.txId,
    this.read = false,
  });
  final String id, title, body;
  final NotificationKind kind;
  final DateTime createdAt;
  final String? txId;
  bool read;
}

class SupportRequest {
  SupportRequest({
    required this.id,
    required this.reason,
    required this.details,
    required this.createdAt,
    this.txId,
    this.resolved = false,
  });
  final String id, details;
  final SupportReason reason;
  final DateTime createdAt;
  final String? txId;
  final bool resolved;
}

/// What a money flow wants to do; turned into a [Tx] only after auth succeeds.
class Draft {
  Draft({
    required this.type,
    required this.amount,
    required this.counterparty,
    this.counterpartyDetail = '',
    this.message = '',
    this.sourceId,
    this.billId,
  });
  final TxType type;
  final int amount;
  final String counterparty, counterpartyDetail, message;
  final String? sourceId, billId;
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  // Seed names are precomposed (NFC), so one code unit is one letter.
  if (parts.length == 1) {
    return parts.first[0].toUpperCase();
  }
  return (parts[parts.length - 2][0] + parts.last[0]).toUpperCase();
}

class Store extends ChangeNotifier {
  Store({DateTime? now}) {
    _seed(now ?? DateTime.now());
  }

  // ── Customer & wallet ─────────────────────────────
  bool signedIn = true;
  String name = 'Trần Minh Anh';
  String phone = '0901 234 567';
  String idNumber = '001*******45';
  late DateTime idExpiry;
  KycStatus kyc = KycStatus.verified;
  WalletStatus walletStatus = WalletStatus.active;
  bool deviceBiometric = true;
  String pin = '';
  int balance = 0;
  bool balanceHidden = false;

  final txs = <Tx>[];
  final sources = <FundingSource>[];
  final contacts = <Contact>[];
  final bankRecipients = <BankRecipient>[];
  final merchants = <Merchant>[];
  final billers = <Biller>[];
  final bills = <Bill>[];
  final notifications = <AppNotification>[];
  final supportRequests = <SupportRequest>[];

  String get firstName => name.split(' ').skip(1).join(' ');
  String get walletNumber => phone;

  int get pendingOut => txs
      .where((t) => t.status == TxStatus.pending && !t.isIn)
      .fold(0, (s, t) => s + t.amount + t.fee);
  int get available => balance - pendingOut;
  int get unread => notifications.where((n) => !n.read).length;

  FundingSource? get defaultSource =>
      sources.where((s) => s.isDefault).firstOrNull ?? sources.firstOrNull;

  Tx? tx(String id) => txs.where((t) => t.id == id).firstOrNull;

  List<Tx> get sorted =>
      [...txs]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// First matching gate (rules.md#gates), or null when money actions are allowed.
  Gate? get gate => gateFor(
    kyc: kyc,
    walletStatus: walletStatus,
    hasSource: sources.isNotEmpty,
  );

  // ── Derived counters (rules.md#limits, #step-up, #fees) ──
  int generalUsed(DateTime now) => monthUsage(txs, now, essential: false);
  int essentialUsed(DateTime now) => monthUsage(txs, now, essential: true);
  int dayCounter(DateTime now) => dayCounterOf(txs, now);
  int freeSlotsLeft(DateTime now) => freeSlotsLeftOf(txs, now);

  final _rand = Random();
  String _newTxId() =>
      'WL${List.generate(12, (_) => _rand.nextInt(10)).join()}';

  // ── Mutations ─────────────────────────────────────
  void toggleBalance() {
    balanceHidden = !balanceHidden;
    notifyListeners();
  }

  /// Creates the transaction after a successful step-up and applies it.
  Tx commit(Draft d, AuthMethod method, {DateTime? now}) {
    final t0 = now ?? DateTime.now();
    final fee = feeFor(d.type, d.amount, freeSlotsLeft(t0));
    final pendingType =
        d.type == TxType.bankTransfer ||
        d.type == TxType.withdraw ||
        d.type == TxType.bill;
    final tx = Tx(
      id: _newTxId(),
      type: d.type,
      status: pendingType ? TxStatus.pending : TxStatus.success,
      amount: d.amount,
      fee: fee,
      counterparty: d.counterparty,
      counterpartyDetail: d.counterpartyDetail,
      message: d.message,
      sourceId: d.sourceId,
      authMethod: method,
      createdAt: t0,
      pendingReason: pendingType
          ? (d.type == TxType.bill ? 'biller_settling' : 'bank_processing')
          : null,
      essential: d.type == TxType.bill,
    );
    txs.add(tx);
    // Pending debits leave available via pendingOut; balance moves when they settle.
    if (tx.status == TxStatus.success) balance += tx.signed;
    if (d.billId != null) {
      final bill = bills.firstWhere((b) => b.id == d.billId);
      bill.status = BillStatus.settling;
      bill.txId = tx.id;
    }
    _notifyBalance(tx);
    if (pendingType) {
      // Prototype: pending work settles on its own after a short wait.
      Timer(const Duration(seconds: 20), () => _settle(tx));
    }
    notifyListeners();
    return tx;
  }

  void _settle(Tx tx) {
    if (tx.status != TxStatus.pending) return;
    tx.status = TxStatus.success;
    tx.updatedAt = DateTime.now();
    balance += tx.signed;
    final bill = bills.where((b) => b.txId == tx.id).firstOrNull;
    if (bill != null) bill.status = BillStatus.paid;
    notifications.add(
      AppNotification(
        id: 'N${notifications.length + 1}',
        kind: NotificationKind.balanceChange,
        title: '${typeLabel[tx.type]} thành công',
        body: '${tx.counterparty}: giao dịch đã hoàn tất.',
        createdAt: tx.updatedAt,
        txId: tx.id,
      ),
    );
    notifyListeners();
  }

  void _notifyBalance(Tx tx) {
    final sign = tx.isIn ? '+' : '−';
    notifications.add(
      AppNotification(
        id: 'N${notifications.length + 1}',
        kind: NotificationKind.balanceChange,
        title: tx.status == TxStatus.pending
            ? 'Tiền đang được giữ'
            : 'Biến động số dư',
        body:
            '$sign${_fmt(tx.amount + (tx.isIn ? 0 : tx.fee))} ₫ · ${typeLabel[tx.type]} · ${tx.counterparty}',
        createdAt: tx.createdAt,
        txId: tx.id,
      ),
    );
  }

  void markRead(AppNotification n) {
    n.read = true;
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notifications) {
      n.read = true;
    }
    notifyListeners();
  }

  void setDefaultSource(FundingSource s) {
    for (final x in sources) {
      x.isDefault = x == s;
    }
    notifyListeners();
  }

  /// Rules: the last linked source cannot be unlinked.
  bool unlink(FundingSource s) {
    if (sources.length <= 1) return false;
    sources.remove(s);
    if (!sources.any((x) => x.isDefault)) sources.first.isDefault = true;
    notifyListeners();
    return true;
  }

  FundingSource link(
    String bankName,
    String accountNumber, {
    bool isCard = false,
  }) {
    final s = FundingSource(
      'S${sources.length + 1}${_rand.nextInt(999)}',
      bankName,
      accountNumber.substring(accountNumber.length - 4),
      isCard: isCard,
      isDefault: sources.isEmpty,
    );
    sources.add(s);
    notifyListeners();
    return s;
  }

  Bill addBill(
    Biller biller,
    String customerCode,
    DateTime now, {
    required int amount,
  }) {
    final b = Bill(
      id: 'B${bills.length + 1}${_rand.nextInt(999)}',
      biller: biller,
      customerCode: customerCode,
      holderName: name.toUpperCase(),
      period: 'Kỳ tháng ${now.month}/${now.year}',
      amount: amount,
      dueDate: now.add(const Duration(days: 9)),
      status: BillStatus.due,
    );
    bills.add(b);
    notifyListeners();
    return b;
  }

  SupportRequest openSupport(
    SupportReason reason,
    String details, {
    String? txId,
  }) {
    final r = SupportRequest(
      id: 'HT${List.generate(8, (_) => _rand.nextInt(10)).join()}',
      reason: reason,
      details: details,
      createdAt: DateTime.now(),
      txId: txId,
    );
    supportRequests.add(r);
    notifyListeners();
    return r;
  }

  void setPin(String value) {
    pin = value;
    notifyListeners();
  }

  void setDeviceBiometric(bool on) {
    deviceBiometric = on;
    notifyListeners();
  }

  void signOut() {
    signedIn = false;
    notifyListeners();
  }

  /// Onboarding finished: a fresh verified wallet (sources linked later, gate #4).
  void completeOnboarding({
    required String phoneNumber,
    required bool needsReview,
  }) {
    phone = phoneNumber;
    kyc = needsReview ? KycStatus.verifying : KycStatus.verified;
    signedIn = true;
    notifyListeners();
  }

  /// A brand-new, empty wallet for a new phone number (onboarding from scratch).
  void startNewWallet(String phoneNumber) {
    txs.clear();
    sources.clear();
    bills.clear();
    notifications.clear();
    supportRequests.clear();
    balance = 0;
    phone = phoneNumber;
    kyc = KycStatus.unverified;
    walletStatus = WalletStatus.active;
    pin = '';
    notifyListeners();
  }

  /// Back to the seeded persona (used by sign-in after sign-out).
  void resetPersona() {
    txs.clear();
    sources.clear();
    contacts.clear();
    bankRecipients.clear();
    merchants.clear();
    billers.clear();
    bills.clear();
    notifications.clear();
    supportRequests.clear();
    kyc = KycStatus.verified;
    walletStatus = WalletStatus.active;
    phone = '0901 234 567';
    _seed(DateTime.now());
    signedIn = true;
    notifyListeners();
  }

  // ── Seed: persona.md, state `ready` ───────────────
  void _seed(DateTime now) {
    final r = Random(17);
    idExpiry = DateTime(now.year + 4, 3, 12);
    sources.addAll([
      FundingSource('S1', 'Vietcombank', '6789', isDefault: true),
      FundingSource('S2', 'Techcombank', '2468'),
      FundingSource('S3', 'MB Bank', '1357', isCard: true),
    ]);
    const names = [
      'Lê Thu Hà',
      'Phạm Quốc Bảo',
      'Đỗ Khánh Linh',
      'Nguyễn Văn Hùng',
      'Vũ Thị Mai',
      'Hoàng Minh Đức',
      'Bùi Ngọc Ánh',
      'Đặng Tuấn Kiệt',
      'Ngô Phương Thảo',
      'Trịnh Gia Huy',
      'Lý Thanh Tâm',
      'Phan Hải Yến',
      'Đinh Công Sơn',
      'Tạ Quỳnh Chi',
      'Mai Đức Thắng',
      'Hồ Bảo Ngọc',
      'Châu Minh Khôi',
      'Lâm Tường Vy',
      'Dương Thế Anh',
      'Quách Ngọc Hân',
      'Nguyễn Hoàng Phương Thảo Nguyệt Quỳnh Như',
      'Trần Văn Lợi',
      'Kiều Diễm My',
      'Tôn Nữ Hồng Nhung',
      'Âu Dương Phong',
      'Mạc Thị Lan',
      'La Văn Cường',
      'Tăng Thanh Hà',
      'Từ Minh Nhật',
      'Văn Thị Thu',
      'Mẹ',
      'Bố',
      'Chị Hương',
      'Anh Tuấn',
      'Cô Lan',
      'Bác Bình',
      'Em Vy',
      'Chú Toàn',
      'Thầy Nam',
      'Bạn Trang',
    ];
    for (var i = 0; i < names.length; i++) {
      contacts.add(
        Contact(
          'C$i',
          names[i],
          '09${(10 + i).toString()} ${(100 + i * 7) % 1000} ${(500 + i * 13) % 1000}'
              .padRight(12, '0'),
          hasWallet: i % 5 != 3,
        ),
      );
    }
    bankRecipients.addAll(const [
      BankRecipient('R1', 'Vietcombank', '0451000123456', 'NGUYEN VAN HUNG'),
      BankRecipient('R2', 'BIDV', '21510004567890', 'PHAM QUOC BAO'),
      BankRecipient(
        'R3',
        'Techcombank',
        '19036688990011',
        'CONG TY TNHH NHA XANH',
      ),
      BankRecipient('R4', 'ACB', '9988776655', 'LE THU HA'),
      BankRecipient('R5', 'VietinBank', '108002233445', 'DO KHANH LINH'),
      BankRecipient('R6', 'MB Bank', '0999123456789', 'TRAN THI HOA'),
    ]);
    const mList = [
      ('Cà phê Phố Cổ', 'Cà phê', 45000),
      ('Highland Bean', 'Cà phê', null),
      ('Cộng Cà phê nhỏ', 'Cà phê', 35000),
      ('Trà Sen Hồ Tây', 'Cà phê', null),
      ('Bánh mì Bà Ba', 'Nhà hàng', 25000),
      ('Siêu thị Hoa Sen', 'Siêu thị', null),
      ('Mini Mart 24h', 'Siêu thị', null),
      ('Phở Gánh Hàng Chiếu', 'Nhà hàng', 65000),
      ('Bún chả Ngõ Huế', 'Nhà hàng', null),
      ('Xăng dầu Kim Liên', 'Xăng', null),
      ('Nhà thuốc An Khang Phúc', 'Nhà thuốc', null),
      ('Cơm tấm Sài Gòn', 'Nhà hàng', 55000),
    ];
    for (var i = 0; i < mList.length; i++) {
      merchants.add(
        Merchant('M$i', mList[i].$1, mList[i].$2, fixedAmount: mList[i].$3),
      );
    }
    billers.addAll(const [
      Biller('E1', 'Điện lực Hồng Hà'),
      Biller('E2', 'Điện lực Đông Phố'),
      Biller('E3', 'Điện lực Tây Hồ Xanh'),
    ]);

    // ~260 transactions over 12 months.
    var id = 0;
    String tid() =>
        'WL${(202600000000 + (id++) * 7919).toString().padLeft(12, '0')}';
    void add(Tx t) => txs.add(t);
    final start = DateTime(now.year - 1, now.month, now.day);
    for (var m = 0; m < 12; m++) {
      final base = DateTime(start.year, start.month + m, 1);
      add(
        Tx(
          id: tid(),
          type: TxType.topup,
          status: TxStatus.success,
          amount: 15000000,
          counterparty: 'Vietcombank',
          counterpartyDetail: 'TK •••• 6789',
          sourceId: 'S1',
          authMethod: AuthMethod.faceMatch,
          createdAt: base.add(const Duration(days: 4, hours: 9, minutes: 12)),
        ),
      );
      add(
        Tx(
          id: tid(),
          type: TxType.bankTransfer,
          status: TxStatus.success,
          amount: 6500000,
          counterparty: 'CONG TY TNHH NHA XANH',
          counterpartyDetail: 'Techcombank · •••• 0011',
          message: 'Tien nha thang ${base.month}',
          authMethod: AuthMethod.pin,
          createdAt: base.add(const Duration(days: 5, hours: 20, minutes: 3)),
        ),
      );
      add(
        Tx(
          id: tid(),
          type: TxType.p2pOut,
          status: TxStatus.success,
          amount: (2 + r.nextInt(4)) * 1000000,
          counterparty: 'Mẹ',
          counterpartyDetail: '0940 296 793',
          message: 'Minh Anh chuyển tiền',
          authMethod: AuthMethod.pin,
          createdAt: base.add(const Duration(days: 6, hours: 19)),
        ),
      );
      add(
        Tx(
          id: tid(),
          type: TxType.bill,
          status: TxStatus.success,
          amount: (450 + r.nextInt(950)) * 1000,
          counterparty: 'Điện lực Hồng Hà',
          counterpartyDetail: 'PD12345678',
          essential: true,
          authMethod: AuthMethod.pin,
          createdAt: base.add(const Duration(days: 12, hours: 8, minutes: 40)),
        ),
      );
      for (var k = 0; k < 15; k++) {
        final mm = merchants[r.nextInt(merchants.length)];
        final amt =
            mm.fixedAmount ??
            (mm.category == 'Siêu thị'
                ? (150 + r.nextInt(1050)) * 1000
                : (35 + r.nextInt(40)) * 1000);
        final when = base.add(
          Duration(
            days: r.nextInt(27),
            hours: 7 + r.nextInt(14),
            minutes: r.nextInt(60),
          ),
        );
        add(
          Tx(
            id: tid(),
            type: TxType.qrMerchant,
            status: TxStatus.success,
            amount: amt,
            counterparty: mm.name,
            counterpartyDetail: mm.category,
            authMethod: AuthMethod.pin,
            createdAt: when,
          ),
        );
      }
      if (m % 2 == 0) {
        final c = contacts[r.nextInt(20)];
        add(
          Tx(
            id: tid(),
            type: TxType.p2pIn,
            status: TxStatus.success,
            amount: (1 + r.nextInt(5)) * 100000,
            counterparty: c.name,
            counterpartyDetail: c.phone,
            message: '${c.name.split(' ').last} chuyển tiền',
            createdAt: base.add(Duration(days: 15 + r.nextInt(10), hours: 12)),
          ),
        );
      }
    }
    // Drop seeded rows dated in the future of "now".
    txs.removeWhere((t) => t.createdAt.isAfter(now));

    // Edge cases (persona.md).
    add(
      Tx(
        id: tid(),
        type: TxType.bankTransfer,
        status: TxStatus.pending,
        amount: 1200000,
        counterparty: 'NGUYEN VAN HUNG',
        counterpartyDetail: 'Vietcombank · •••• 3456',
        message: 'Tra tien an',
        authMethod: AuthMethod.pin,
        pendingReason: 'bank_processing',
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
    );
    add(
      Tx(
        id: tid(),
        type: TxType.qrMerchant,
        status: TxStatus.success,
        amount: 45000,
        counterparty: 'Cà phê Phố Cổ',
        counterpartyDetail: 'Cà phê',
        authMethod: AuthMethod.pin,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
    );
    add(
      Tx(
        id: tid(),
        type: TxType.p2pIn,
        status: TxStatus.success,
        amount: 2000000,
        counterparty: 'Lê Thu Hà',
        counterpartyDetail: '0910 100 500',
        message: 'Hà chuyển tiền',
        createdAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
    );
    final shop = Tx(
      id: tid(),
      type: TxType.qrMerchant,
      status: TxStatus.refunded,
      amount: 386000,
      counterparty: 'Siêu thị Hoa Sen',
      counterpartyDetail: 'Siêu thị',
      authMethod: AuthMethod.pin,
      createdAt: now.subtract(const Duration(days: 5, hours: 2)),
    );
    final refund = Tx(
      id: tid(),
      type: TxType.refund,
      status: TxStatus.success,
      amount: 386000,
      counterparty: 'Siêu thị Hoa Sen',
      counterpartyDetail: 'Hoàn tiền đơn hàng',
      createdAt: now.subtract(const Duration(days: 4, hours: 20)),
      linkedTxId: shop.id,
    );
    shop.linkedTxId = refund.id;
    add(shop);
    add(refund);
    add(
      Tx(
        id: tid(),
        type: TxType.bankTransfer,
        status: TxStatus.failed,
        amount: 3000000,
        counterparty: 'PHAM QUOC BAO',
        counterpartyDetail: 'BIDV · •••• 7890',
        authMethod: AuthMethod.pin,
        failureReason: 'timeout_reversed',
        createdAt: now.subtract(const Duration(days: 7, hours: 1)),
        updatedAt: now.subtract(const Duration(days: 7, minutes: 28)),
      ),
    );
    add(
      Tx(
        id: tid(),
        type: TxType.bill,
        status: TxStatus.pending,
        amount: 286000,
        counterparty: 'Điện lực Tây Hồ Xanh',
        counterpartyDetail: 'PT55500011',
        essential: true,
        authMethod: AuthMethod.pin,
        pendingReason: 'biller_settling',
        createdAt: now.subtract(const Duration(minutes: 50)),
      ),
    );

    // Balance = what the history adds up to, plus an opening amount.
    balance =
        3200000 +
        txs
            .where(
              (t) =>
                  t.status == TxStatus.success || t.status == TxStatus.refunded,
            )
            .fold(0, (s, t) => s + t.signed);

    bills.addAll([
      Bill(
        id: 'B1',
        biller: billers[0],
        customerCode: 'PD12345678',
        holderName: 'TRAN MINH ANH',
        period: 'Kỳ tháng ${now.month}/${now.year}',
        amount: 812000,
        dueDate: now.add(const Duration(days: 3)),
        status: BillStatus.due,
      ),
      Bill(
        id: 'B2',
        biller: billers[2],
        customerCode: 'PT55500011',
        holderName: 'TRAN MINH ANH',
        period: 'Kỳ tháng ${now.month}/${now.year}',
        amount: 286000,
        dueDate: now.add(const Duration(days: 12)),
        status: BillStatus.settling,
        txId: txs.last.id,
      ),
    ]);

    // Notifications: latest balance changes, bill due, security; 8 unread.
    final recent = sorted.take(10).toList();
    for (var i = 0; i < recent.length; i++) {
      final t = recent[i];
      notifications.add(
        AppNotification(
          id: 'N$i',
          kind: NotificationKind.balanceChange,
          title: t.status == TxStatus.pending
              ? 'Tiền đang được giữ'
              : 'Biến động số dư',
          body:
              '${t.isIn ? '+' : '−'}${_fmt(t.amount)} ₫ · ${typeLabel[t.type]} · ${t.counterparty}',
          createdAt: t.createdAt,
          txId: t.id,
          read: i >= 6,
        ),
      );
    }
    notifications.addAll([
      AppNotification(
        id: 'N20',
        kind: NotificationKind.billDue,
        title: 'Hóa đơn sắp đến hạn',
        body: 'Điện lực Hồng Hà · 812.000 ₫ · hạn trong 3 ngày',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      AppNotification(
        id: 'N21',
        kind: NotificationKind.security,
        title: 'Đổi mã PIN thành công',
        body: 'Mã PIN của ví vừa được đổi trên iPhone này.',
        createdAt: now.subtract(const Duration(days: 20)),
        read: true,
      ),
      AppNotification(
        id: 'N22',
        kind: NotificationKind.supportUpdate,
        title: 'Yêu cầu hỗ trợ đã xử lý',
        body: 'HT40817265: giao dịch chuyển đến BIDV đã được hoàn về ví.',
        createdAt: now.subtract(const Duration(days: 6)),
        read: false,
      ),
    ]);
    supportRequests.addAll([
      SupportRequest(
        id: 'HT40817265',
        reason: SupportReason.failedButDebited,
        details: 'Chuyển BIDV báo lỗi nhưng chưa thấy tiền về.',
        createdAt: now.subtract(const Duration(days: 7)),
        resolved: true,
      ),
    ]);
  }
}

String _fmt(int v) =>
    v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// The one app-wide store.
final store = Store();
