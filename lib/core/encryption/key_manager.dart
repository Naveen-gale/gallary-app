import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';

/// Manages encryption keys securely using Android Keystore via flutter_secure_storage.
/// Never stores keys in plaintext, SharedPreferences, or source code.
class KeyManager {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _masterKeyAlias = 'akshu_master_key';
  static const String _pinHashAlias = 'akshu_pin_hash';
  static const String _pinSaltAlias = 'akshu_pin_salt';
  static const String _passwordHashAlias = 'akshu_password_hash';
  static const String _passwordSaltAlias = 'akshu_password_salt';
  static const String _setupCompleteAlias = 'akshu_setup_complete';
  static const String _settingsAlias = 'akshu_security_settings';

  /// Generate and store a 256-bit master encryption key.
  static Future<void> generateMasterKey() async {
    final existing = await _secureStorage.read(key: _masterKeyAlias);
    if (existing != null) return; // Don't overwrite existing key

    final random = Random.secure();
    final key = Uint8List(32);
    for (int i = 0; i < 32; i++) {
      key[i] = random.nextInt(256);
    }
    await _secureStorage.write(
      key: _masterKeyAlias,
      value: base64Encode(key),
    );
  }

  /// Retrieve the master encryption key.
  static Future<Uint8List?> getMasterKey() async {
    final encoded = await _secureStorage.read(key: _masterKeyAlias);
    if (encoded == null) return null;
    return base64Decode(encoded);
  }

  /// Hash and store a PIN using PBKDF2-like derivation (SHA-256 with salt).
  static Future<void> setPin(String pin) async {
    final salt = _generateSalt();
    final hash = _hashWithSalt(pin, salt);
    await _secureStorage.write(key: _pinSaltAlias, value: base64Encode(salt));
    await _secureStorage.write(key: _pinHashAlias, value: hash);
  }

  /// Verify a PIN against the stored hash.
  static Future<bool> verifyPin(String pin) async {
    final saltEncoded = await _secureStorage.read(key: _pinSaltAlias);
    final storedHash = await _secureStorage.read(key: _pinHashAlias);
    if (saltEncoded == null || storedHash == null) return false;
    final salt = base64Decode(saltEncoded);
    final hash = _hashWithSalt(pin, salt);
    return hash == storedHash;
  }

  /// Check if PIN is configured.
  static Future<bool> hasPinSet() async {
    final hash = await _secureStorage.read(key: _pinHashAlias);
    return hash != null;
  }

  /// Hash and store a password.
  static Future<void> setPassword(String password) async {
    final salt = _generateSalt();
    final hash = _hashWithSalt(password, salt);
    await _secureStorage.write(key: _passwordSaltAlias, value: base64Encode(salt));
    await _secureStorage.write(key: _passwordHashAlias, value: hash);
  }

  /// Verify a password against the stored hash.
  static Future<bool> verifyPassword(String password) async {
    final saltEncoded = await _secureStorage.read(key: _passwordSaltAlias);
    final storedHash = await _secureStorage.read(key: _passwordHashAlias);
    if (saltEncoded == null || storedHash == null) return false;
    final salt = base64Decode(saltEncoded);
    final hash = _hashWithSalt(password, salt);
    return hash == storedHash;
  }

  /// Check if password is configured.
  static Future<bool> hasPasswordSet() async {
    final hash = await _secureStorage.read(key: _passwordHashAlias);
    return hash != null;
  }

  /// Mark setup as complete.
  static Future<void> setSetupComplete() async {
    await _secureStorage.write(key: _setupCompleteAlias, value: 'true');
  }

  /// Check if setup is complete.
  static Future<bool> isSetupComplete() async {
    final value = await _secureStorage.read(key: _setupCompleteAlias);
    return value == 'true';
  }

  /// Store security settings JSON.
  static Future<void> saveSecuritySettings(String settingsJson) async {
    await _secureStorage.write(key: _settingsAlias, value: settingsJson);
  }

  /// Retrieve security settings JSON.
  static Future<String?> getSecuritySettings() async {
    return await _secureStorage.read(key: _settingsAlias);
  }

  // ── Private helpers ──

  static Uint8List _generateSalt() {
    final random = Random.secure();
    final salt = Uint8List(32);
    for (int i = 0; i < 32; i++) {
      salt[i] = random.nextInt(256);
    }
    return salt;
  }

  /// Multi-round salted hash for credential storage.
  /// Uses 100,000 iterations of HMAC-SHA256 for key stretching.
  static String _hashWithSalt(String input, Uint8List salt) {
    List<int> key = utf8.encode(input);
    for (int i = 0; i < 100000; i++) {
      final hmac = Hmac(sha256, key);
      key = hmac.convert(salt).bytes;
    }
    return base64Encode(key);
  }
}
