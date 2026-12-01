enum ArrivalScanKind { bookingCode, signedToken }

class ArrivalScanInput {
  const ArrivalScanInput._(this.kind, this.value);
  final ArrivalScanKind kind;
  final String value;
  static ArrivalScanInput parse(String text, {bool manual = false}) {
    final value = text.trim();
    if (value.isEmpty || value.length > 4096) {
      throw const FormatException('El código está vacío o no es válido.');
    }
    final code = value.toUpperCase();
    if (RegExp(r'^SAL-[A-Z0-9]{10}$').hasMatch(code) ||
        RegExp(r'^SY-\d{6}-\d{4,8}$').hasMatch(code)) {
      return ArrivalScanInput._(ArrivalScanKind.bookingCode, code);
    }
    if (!manual &&
        RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$')
            .hasMatch(value)) {
      // Only the server verifies the signature, expiry, ownership and appointment window.
      return ArrivalScanInput._(ArrivalScanKind.signedToken, value);
    }
    throw FormatException(
      manual
          ? 'Ingresa el código de reserva, por ejemplo SAL-AB12CD34EF.'
          : 'Este QR no contiene una reserva de SaludYa.',
    );
  }

  @override
  String toString() => 'ArrivalScanInput($kind)';
}
