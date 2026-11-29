import 'package:cupertino_ui/cupertino_ui.dart';

/// Persona data for Home (spec/ia/persona.md, account state `ready`).
/// shortcut: times are fixed strings, move to DateTime when History lands.
const customerFirstName = 'Minh Anh';
const customerInitials = 'MA';
const balance = 13650000;
const pendingOut = 1200000; // one bank_transfer pending 20 min ago
const available = balance - pendingOut;

enum TxStatus { success, pending, failed, refunded }

class Tx {
  const Tx(this.title, this.subtitle, this.amount, this.status, this.icon);
  final String title, subtitle;
  final int amount; // negative = money out
  final TxStatus status;
  final IconData icon;
}

const recentActivity = [
  Tx(
    'Nguyễn Văn Hùng',
    'Vietcombank · 20 phút trước',
    -1200000,
    TxStatus.pending,
    CupertinoIcons.building_2_fill,
  ),
  Tx(
    'Cà phê Phố Cổ',
    'Quét mã · 08:12',
    -45000,
    TxStatus.success,
    CupertinoIcons.qrcode,
  ),
  Tx(
    'Lê Thu Hà',
    'Nhận tiền · Hôm qua',
    2000000,
    TxStatus.success,
    CupertinoIcons.arrow_down_left,
  ),
  Tx(
    'Siêu thị Hoa Sen',
    'Quét mã · 24/11',
    -386000,
    TxStatus.refunded,
    CupertinoIcons.qrcode,
  ),
  Tx(
    'Phạm Quốc Bảo',
    'BIDV · 22/11',
    -3000000,
    TxStatus.failed,
    CupertinoIcons.building_2_fill,
  ),
];

const recentRecipients = [
  (name: 'Lê Thu Hà', initials: 'TH'),
  (name: 'Mẹ', initials: 'M'),
  (name: 'Nguyễn Hoàng Phương Thảo Nguyệt Quỳnh Như', initials: 'QN'),
  (name: 'Phạm Quốc Bảo', initials: 'QB'),
  (name: 'Đỗ Khánh Linh', initials: 'KL'),
];

const billDue = (
  biller: 'Điện lực Hồng Hà',
  period: 'Kỳ tháng 11/2026',
  amount: 812000,
  due: 'Hạn 02/12 · còn 3 ngày',
);
