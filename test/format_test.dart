import 'package:flutter_test/flutter_test.dart';
import 'package:wallet/format.dart';

void main() {
  test('vnd groups thousands with dots', () {
    expect(vnd(0), '0 ₫');
    expect(vnd(45000), '45.000 ₫');
    expect(vnd(128450000), '128.450.000 ₫');
  });

  test('vnd signs', () {
    expect(vnd(-1200000), '−1.200.000 ₫');
    expect(vnd(2000000, sign: true), '+2.000.000 ₫');
    expect(vnd(2000000), '2.000.000 ₫');
  });
}
