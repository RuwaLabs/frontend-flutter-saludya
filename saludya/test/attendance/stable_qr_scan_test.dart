import 'package:flutter_test/flutter_test.dart';
import 'package:saludya/features/attendance/application/stable_qr_scan.dart';

void main() {
  test('requires the same QR in multiple frames for at least one second', () {
    final scan = StableQrScan();
    final start = DateTime.utc(2026, 12, 2);

    expect(scan.observe('first', start), isNull);
    expect(
      scan.observe('first', start.add(const Duration(milliseconds: 500))),
      isNull,
    );
    expect(
      scan.observe('first', start.add(const Duration(milliseconds: 999))),
      isNull,
    );
    expect(
      scan.observe('first', start.add(const Duration(seconds: 1))),
      'first',
    );
    expect(
      scan.observe('first', start.add(const Duration(milliseconds: 1100))),
      isNull,
    );
  });

  test('a different QR or a gap starts a fresh confirmation', () {
    final scan = StableQrScan();
    final start = DateTime.utc(2026, 12, 2);

    expect(scan.observe('first', start), isNull);
    expect(
      scan.observe('second', start.add(const Duration(milliseconds: 500))),
      isNull,
    );
    expect(
      scan.observe('second', start.add(const Duration(seconds: 1))),
      isNull,
    );
    expect(
      scan.observe('second', start.add(const Duration(milliseconds: 1500))),
      'second',
    );

    scan.reset();
    expect(
      scan.observe('second', start.add(const Duration(seconds: 2))),
      isNull,
    );
    expect(
      scan.observe('second', start.add(const Duration(milliseconds: 3500))),
      isNull,
    );
  });
}
