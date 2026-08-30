import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../models/security_settings.dart';
import '../encryption/key_manager.dart';
import 'failed_attempt_tracker.dart';

/// Central security/authentication service.
/// Every sensitive operation must pass through SecurityGuard.
class SecurityGuard extends ChangeNotifier {
  final LocalAuthentication _localAuth = LocalAuthentication();
  SecuritySettings _settings = const SecuritySettings();
  bool _isAuthenticated = false;
  bool _isLocked = true;
  DateTime? _lastAuthTime;
  bool _biometricsAvailable = false;

  SecuritySettings get settings => _settings;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLocked => _isLocked;
  bool get biometricsAvailable => _biometricsAvailable;
  bool get hasAnyAuthMethod =>
      _settings.pinEnabled || _settings.passwordEnabled || _settings.biometricEnabled;

  Future<void> initialize() async {
    await _loadSettings();
    await _checkBiometrics();
    final setupComplete = await KeyManager.isSetupComplete();
    if (!setupComplete) {
      _isLocked = false;
      _isAuthenticated = true;
    }
  }

  Future<void> _loadSettings() async {
    try {
      final json = await KeyManager.getSecuritySettings();
      if (json != null) {
        _settings = SecuritySettings.fromMap(jsonDecode(json));
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> saveSettings(SecuritySettings newSettings) async {
    _settings = newSettings;
    await KeyManager.saveSecuritySettings(jsonEncode(newSettings.toMap()));
    notifyListeners();
  }

  Future<void> _checkBiometrics() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      _biometricsAvailable = canCheck || isDeviceSupported;
    } catch (_) {
      _biometricsAvailable = false;
    }
  }

  /// Main authentication method. Returns true if authenticated.
  Future<bool> authenticate(BuildContext context, {String reason = 'Authenticate to continue'}) async {
    if (!hasAnyAuthMethod) return true;

    if (FailedAttemptTracker.isLockedOut) {
      final remaining = FailedAttemptTracker.lockoutRemaining;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Too many attempts. Try again in ${remaining.inSeconds}s'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    }

    // Try biometric first if enabled and available
    if (_settings.biometricEnabled && _biometricsAvailable) {
      try {
        final success = await _localAuth.authenticate(
          localizedReason: reason,
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        );
        if (success) {
          _onAuthSuccess();
          return true;
        }
      } catch (_) {
        // Fall through to PIN/password
      }
    }

    // Fall back to PIN/password
    if (_settings.pinEnabled || _settings.passwordEnabled) {
      if (!context.mounted) return false;
      final result = await _showPinDialog(context);
      if (result == true) {
        _onAuthSuccess();
        return true;
      } else {
        FailedAttemptTracker.recordFailure();
        return false;
      }
    }

    return false;
  }

  /// Check if user can open a photo (respects auth mode).
  Future<bool> canOpenPhoto(BuildContext context, {bool isLocked = false}) async {
    switch (_settings.authMode) {
      case AuthMode.everyPhoto:
        return await authenticate(context, reason: 'Authenticate to view photo');
      case AuthMode.lockedOnly:
        if (isLocked) {
          return await authenticate(context, reason: 'Authenticate to view locked photo');
        }
        return true;
      case AuthMode.sensitiveActions:
        if (isLocked) {
          return await authenticate(context, reason: 'Authenticate to view locked photo');
        }
        return true;
      case AuthMode.afterTimeout:
        if (_isWithinTimeout()) return true;
        return await authenticate(context, reason: 'Session expired. Authenticate to continue');
      case AuthMode.maxSecurity:
        return await authenticate(context, reason: 'Authenticate to view photo');
    }
  }

  /// Check if user can perform share action.
  Future<bool> canShare(BuildContext context) async {
    if (_settings.requireAuthForShare || _settings.authMode == AuthMode.maxSecurity) {
      return await authenticate(context, reason: 'Authenticate to share');
    }
    return true;
  }

  /// Check if user can perform delete action.
  Future<bool> canDelete(BuildContext context) async {
    if (_settings.requireAuthForDelete || _settings.authMode == AuthMode.maxSecurity) {
      return await authenticate(context, reason: 'Authenticate to delete');
    }
    return true;
  }

  /// Check if user can export.
  Future<bool> canExport(BuildContext context) async {
    if (_settings.requireAuthForExport || _settings.authMode == AuthMode.maxSecurity) {
      return await authenticate(context, reason: 'Authenticate to export');
    }
    return true;
  }

  /// Check if user can edit.
  Future<bool> canEdit(BuildContext context) async {
    if (_settings.requireAuthForEdit || _settings.authMode == AuthMode.maxSecurity) {
      return await authenticate(context, reason: 'Authenticate to edit');
    }
    return true;
  }

  /// Check if user can change security settings.
  Future<bool> canChangeSecuritySettings(BuildContext context) async {
    if (_settings.requireAuthForSecuritySettings) {
      return await authenticate(context, reason: 'Authenticate to change security settings');
    }
    return true;
  }

  /// Check if user can open a locked album.
  Future<bool> canOpenLockedAlbum(BuildContext context) async {
    return await authenticate(context, reason: 'Authenticate to open locked album');
  }

  /// Handle app lifecycle — lock when backgrounded.
  void onAppPaused() {
    if (_settings.autoLockDuration == AutoLockDuration.immediately) {
      lock();
    }
    _lastAuthTime = DateTime.now();
  }

  /// Handle app resume — check if should stay locked.
  void onAppResumed() {
    if (_settings.autoLockDuration == AutoLockDuration.never) return;
    if (_settings.autoLockDuration == AutoLockDuration.immediately) return; // Already locked

    final timeout = _settings.autoLockDuration.duration;
    if (timeout == null) return;

    if (_lastAuthTime != null) {
      final elapsed = DateTime.now().difference(_lastAuthTime!);
      if (elapsed > timeout) {
        lock();
      }
    }
  }

  void lock() {
    _isAuthenticated = false;
    _isLocked = true;
    notifyListeners();
  }

  void _onAuthSuccess() {
    _isAuthenticated = true;
    _isLocked = false;
    _lastAuthTime = DateTime.now();
    FailedAttemptTracker.reset();
    notifyListeners();
  }

  bool _isWithinTimeout() {
    if (_lastAuthTime == null) return false;
    final timeout = _settings.autoLockDuration.duration;
    if (timeout == null) return true; // Never timeout
    final elapsed = DateTime.now().difference(_lastAuthTime!);
    return elapsed <= timeout;
  }

  Future<bool?> _showPinDialog(BuildContext context) async {
    final controller = TextEditingController();
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Enter PIN'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter your PIN',
            counterText: '',
          ),
          onSubmitted: (value) async {
            final valid = await KeyManager.verifyPin(value);
            if (context.mounted) Navigator.of(context).pop(valid);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final valid = await KeyManager.verifyPin(controller.text);
              if (context.mounted) Navigator.of(context).pop(valid);
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }
}
