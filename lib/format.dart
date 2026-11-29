/// VND, whole đồng, dot thousands: 1234567 -> "1.234.567 ₫".
String vnd(int amount, {bool sign = false}) {
  final digits = amount.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '.',
  );
  final prefix = amount < 0 ? '−' : (sign && amount > 0 ? '+' : '');
  return '$prefix$grouped ₫';
}
