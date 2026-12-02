/// Requires repeated readings of the same code before a camera scan is accepted.
class StableQrScan {
  StableQrScan({
    this.hold = const Duration(seconds: 1),
    this.maxGap = const Duration(milliseconds: 1200),
    this.minObservations = 3,
  });

  final Duration hold;
  final Duration maxGap;
  final int minObservations;

  String? _candidate;
  DateTime? _firstSeen;
  DateTime? _lastSeen;
  int _observations = 0;
  bool _submitted = false;

  String? observe(String? value, DateTime now) {
    if (value == null) {
      if (_lastSeen != null && now.difference(_lastSeen!) > maxGap) reset();
      return null;
    }
    if (value != _candidate ||
        _lastSeen == null ||
        now.isBefore(_lastSeen!) ||
        now.difference(_lastSeen!) > maxGap) {
      _candidate = value;
      _firstSeen = now;
      _lastSeen = now;
      _observations = 1;
      _submitted = false;
      return null;
    }
    _lastSeen = now;
    _observations++;
    if (!_submitted &&
        _observations >= minObservations &&
        now.difference(_firstSeen!) >= hold) {
      _submitted = true;
      return value;
    }
    return null;
  }

  void reset() {
    _candidate = null;
    _firstSeen = null;
    _lastSeen = null;
    _observations = 0;
    _submitted = false;
  }
}
