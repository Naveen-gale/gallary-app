import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'key_manager.dart';

/// AES-256-GCM encryption service for protecting vault photos.
/// Uses authenticated encryption — ciphertext cannot be tampered with.
class EncryptionService {
  static const int _nonceLength = 12; // 96-bit nonce for GCM
  static const int _tagLength = 16; // 128-bit auth tag

  /// Encrypt a file and write to the output path.
  /// Format: [12-byte nonce][ciphertext+tag]
  static Future<bool> encryptFile(String inputPath, String outputPath) async {
    try {
      final key = await KeyManager.getMasterKey();
      if (key == null) return false;

      final inputFile = File(inputPath);
      if (!await inputFile.exists()) return false;

      final plaintext = await inputFile.readAsBytes();
      final encrypted = _encrypt(plaintext, key);
      if (encrypted == null) return false;

      final outputFile = File(outputPath);
      await outputFile.parent.create(recursive: true);
      await outputFile.writeAsBytes(encrypted);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Decrypt a file and return the decrypted bytes.
  static Future<Uint8List?> decryptFile(String encryptedPath) async {
    try {
      final key = await KeyManager.getMasterKey();
      if (key == null) return null;

      final file = File(encryptedPath);
      if (!await file.exists()) return null;

      final data = await file.readAsBytes();
      return _decrypt(data, key);
    } catch (_) {
      return null;
    }
  }

  /// Encrypt bytes in memory.
  static Uint8List? _encrypt(Uint8List plaintext, Uint8List key) {
    try {
      final nonce = _generateNonce();
      final cipher = GCMBlockCipher(AESEngine());
      final params = AEADParameters(
        KeyParameter(key),
        _tagLength * 8,
        nonce,
        Uint8List(0),
      );
      cipher.init(true, params);

      final ciphertext = Uint8List(cipher.getOutputSize(plaintext.length));
      final len = cipher.processBytes(plaintext, 0, plaintext.length, ciphertext, 0);
      cipher.doFinal(ciphertext, len);

      // Prepend nonce to ciphertext
      final result = Uint8List(_nonceLength + ciphertext.length);
      result.setRange(0, _nonceLength, nonce);
      result.setRange(_nonceLength, result.length, ciphertext);
      return result;
    } catch (_) {
      return null;
    }
  }

  /// Decrypt bytes in memory.
  static Uint8List? _decrypt(Uint8List data, Uint8List key) {
    try {
      if (data.length < _nonceLength + _tagLength) return null;

      final nonce = data.sublist(0, _nonceLength);
      final ciphertext = data.sublist(_nonceLength);

      final cipher = GCMBlockCipher(AESEngine());
      final params = AEADParameters(
        KeyParameter(key),
        _tagLength * 8,
        nonce,
        Uint8List(0),
      );
      cipher.init(false, params);

      final plaintext = Uint8List(cipher.getOutputSize(ciphertext.length));
      final len = cipher.processBytes(ciphertext, 0, ciphertext.length, plaintext, 0);
      cipher.doFinal(plaintext, len);

      return plaintext;
    } catch (_) {
      return null;
    }
  }

  static Uint8List _generateNonce() {
    final random = Random.secure();
    final nonce = Uint8List(_nonceLength);
    for (int i = 0; i < _nonceLength; i++) {
      nonce[i] = random.nextInt(256);
    }
    return nonce;
  }
}
