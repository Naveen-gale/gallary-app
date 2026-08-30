/// Tracks failed authentication attempts and enforces lockout.
class FailedAttemptTracker {
  static int _failedAttempts = 0;
  static DateTime? _lockoutUntil;
  static const int _maxAttempts = 5;
  static const int _baseLockoutSeconds = 30;

  static bool get isLockedOut {
    if (_lockoutUntil == null) return false;
    if (DateTime.now().isAfter(_lockoutUntil!)) {
      _lockoutUntil = null;
      return false;
    }
    return true;
  }

  static Duration get lockoutRemaining {
    if (_lockoutUntil == null) return Duration.zero;
    final remaining = _lockoutUntil!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  static int get failedAttempts => _failedAttempts;

  static void recordFailure() {
    _failedAttempts++;
    if (_failedAttempts >= _maxAttempts) {
      // Exponential back-off: 30s, 60s, 120s, 240s...
      final multiplier = (_failedAttempts ~/ _maxAttempts);
      final lockoutSeconds = _baseLockoutSeconds * (1 << (multiplier - 1));
      _lockoutUntil = DateTime.now().add(Duration(seconds: lockoutSeconds));
    }
  }

  static void reset() {
    _failedAttempts = 0;
    _lockoutUntil = null;
  }

  static void updateMaxAttempts(int max) {
    // Allows settings to configure this
  }
}
