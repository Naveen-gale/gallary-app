import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';
import '../../models/photo_model.dart';
import '../../services/database_service.dart';
import '../encryption/encryption_service.dart';

/// Handles photo file operations — import, storage, thumbnails, deletion.
class PhotoStorage {
  static const _uuid = Uuid();

  static String? _photoDirPath;
  static String? _thumbDirPath;
  static String? _vaultDirPath;

  static Future<void> initialize() async {
    final appDir = await getApplicationDocumentsDirectory();

    _photoDirPath = p.join(appDir.path, 'photos');
    _thumbDirPath = p.join(appDir.path, 'thumbnails');
    _vaultDirPath = p.join(appDir.path, 'vault');

    await Directory(_photoDirPath!).create(recursive: true);
    await Directory(_thumbDirPath!).create(recursive: true);
    await Directory(_vaultDirPath!).create(recursive: true);
  }

  /// Import a photo from a file path. Returns the PhotoModel or null.
  static Future<PhotoModel?> importPhoto(String sourcePath) async {
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) return null;

      final id = _uuid.v4();
      final originalFilename = p.basename(sourcePath);
      final ext = p.extension(sourcePath).toLowerCase();
      final fileType = _getFileType(ext);
      final filename = '$id$ext';

      // Copy to app storage
      final destPath = p.join(_photoDirPath!, filename);
      await sourceFile.copy(destPath);

      // Get file info
      final stat = await File(destPath).stat();
      final fileSize = stat.size;

      // Generate thumbnail
      String? thumbnailPath;
      int? width, height;
      try {
        final bytes = await File(destPath).readAsBytes();
        final decoded = img.decodeImage(bytes);
        if (decoded != null) {
          width = decoded.width;
          height = decoded.height;
          final thumb = img.copyResize(decoded, width: 300);
          final thumbFilename = '${id}_thumb.jpg';
          thumbnailPath = p.join(_thumbDirPath!, thumbFilename);
          await File(thumbnailPath).writeAsBytes(img.encodeJpg(thumb, quality: 80));
        }
      } catch (_) {
        // Thumbnail generation failed — photo is still imported
      }

      final photo = PhotoModel(
        id: id,
        filename: filename,
        originalFilename: originalFilename,
        storagePath: destPath,
        thumbnailPath: thumbnailPath,
        fileType: fileType,
        fileSize: fileSize,
        width: width,
        height: height,
        dateAdded: DateTime.now(),
        dateTaken: stat.modified,
      );

      await DatabaseService.insertPhoto(photo);
      return photo;
    } catch (_) {
      return null;
    }
  }

  /// Import from bytes (for share-received images).
  static Future<PhotoModel?> importFromBytes(Uint8List bytes, String originalFilename) async {
    try {
      final id = _uuid.v4();
      final ext = p.extension(originalFilename).toLowerCase();
      final safeExt = ext.isNotEmpty ? ext : '.jpg';
      final filename = '$id$safeExt';
      final destPath = p.join(_photoDirPath!, filename);

      await File(destPath).writeAsBytes(bytes);

      String? thumbnailPath;
      int? width, height;
      try {
        final decoded = img.decodeImage(bytes);
        if (decoded != null) {
          width = decoded.width;
          height = decoded.height;
          final thumb = img.copyResize(decoded, width: 300);
          final thumbFilename = '${id}_thumb.jpg';
          thumbnailPath = p.join(_thumbDirPath!, thumbFilename);
          await File(thumbnailPath).writeAsBytes(img.encodeJpg(thumb, quality: 80));
        }
      } catch (_) {}

      final photo = PhotoModel(
        id: id,
        filename: filename,
        originalFilename: originalFilename,
        storagePath: destPath,
        thumbnailPath: thumbnailPath,
        fileType: _getFileType(safeExt),
        fileSize: bytes.length,
        width: width,
        height: height,
        dateAdded: DateTime.now(),
      );

      await DatabaseService.insertPhoto(photo);
      return photo;
    } catch (_) {
      return null;
    }
  }

  /// Lock a photo — encrypt and move to vault.
  static Future<PhotoModel?> lockPhoto(PhotoModel photo) async {
    try {
      final encryptedFilename = '${photo.id}.enc';
      final encryptedPath = p.join(_vaultDirPath!, encryptedFilename);

      final success = await EncryptionService.encryptFile(
        photo.storagePath,
        encryptedPath,
      );
      if (!success) return null;

      // Delete the plaintext copy
      final plainFile = File(photo.storagePath);
      if (await plainFile.exists()) {
        await plainFile.delete();
      }

      // Encrypt the thumbnail too
      String? encThumbPath;
      if (photo.thumbnailPath != null) {
        encThumbPath = p.join(_vaultDirPath!, '${photo.id}_thumb.enc');
        await EncryptionService.encryptFile(photo.thumbnailPath!, encThumbPath);
        final thumbFile = File(photo.thumbnailPath!);
        if (await thumbFile.exists()) {
          await thumbFile.delete();
        }
      }

      final updated = photo.copyWith(
        isLocked: true,
        isEncrypted: true,
        storagePath: encryptedPath,
        thumbnailPath: encThumbPath,
      );
      await DatabaseService.updatePhoto(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Unlock a photo — decrypt and move back to photos.
  static Future<PhotoModel?> unlockPhoto(PhotoModel photo) async {
    try {
      if (!photo.isEncrypted) {
        final updated = photo.copyWith(isLocked: false);
        await DatabaseService.updatePhoto(updated);
        return updated;
      }

      final ext = p.extension(photo.originalFilename).toLowerCase();
      final safeExt = ext.isNotEmpty ? ext : '.jpg';
      final newFilename = '${photo.id}$safeExt';
      final newPath = p.join(_photoDirPath!, newFilename);

      final decrypted = await EncryptionService.decryptFile(photo.storagePath);
      if (decrypted == null) return null;

      await File(newPath).writeAsBytes(decrypted);

      // Delete encrypted file
      final encFile = File(photo.storagePath);
      if (await encFile.exists()) await encFile.delete();

      // Decrypt thumbnail
      String? newThumbPath;
      if (photo.thumbnailPath != null) {
        final thumbBytes = await EncryptionService.decryptFile(photo.thumbnailPath!);
        if (thumbBytes != null) {
          newThumbPath = p.join(_thumbDirPath!, '${photo.id}_thumb.jpg');
          await File(newThumbPath).writeAsBytes(thumbBytes);
          final encThumb = File(photo.thumbnailPath!);
          if (await encThumb.exists()) await encThumb.delete();
        }
      }

      final updated = photo.copyWith(
        isLocked: false,
        isEncrypted: false,
        storagePath: newPath,
        filename: newFilename,
        thumbnailPath: newThumbPath,
      );
      await DatabaseService.updatePhoto(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Move photo to trash.
  static Future<PhotoModel?> trashPhoto(PhotoModel photo) async {
    try {
      final updated = photo.copyWith(
        state: PhotoState.trash,
        trashedAt: DateTime.now(),
      );
      await DatabaseService.updatePhoto(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Restore photo from trash.
  static Future<PhotoModel?> restorePhoto(PhotoModel photo) async {
    try {
      final updated = photo.copyWith(
        state: PhotoState.normal,
        trashedAt: null,
      );
      await DatabaseService.updatePhoto(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Permanently delete a photo and its files.
  static Future<bool> permanentlyDelete(PhotoModel photo) async {
    try {
      // Delete storage file
      final file = File(photo.storagePath);
      if (await file.exists()) await file.delete();

      // Delete thumbnail
      if (photo.thumbnailPath != null) {
        final thumb = File(photo.thumbnailPath!);
        if (await thumb.exists()) await thumb.delete();
      }

      await DatabaseService.deletePhoto(photo.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Get the decrypted bytes of a photo for display.
  static Future<Uint8List?> getPhotoBytes(PhotoModel photo) async {
    try {
      if (photo.isEncrypted) {
        return await EncryptionService.decryptFile(photo.storagePath);
      } else {
        final file = File(photo.storagePath);
        if (await file.exists()) {
          return await file.readAsBytes();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Get thumbnail bytes (decrypted if needed).
  static Future<Uint8List?> getThumbnailBytes(PhotoModel photo) async {
    try {
      if (photo.thumbnailPath == null) return null;
      if (photo.isEncrypted) {
        return await EncryptionService.decryptFile(photo.thumbnailPath!);
      } else {
        final file = File(photo.thumbnailPath!);
        if (await file.exists()) return await file.readAsBytes();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Save edited photo.
  static Future<PhotoModel?> saveEditedPhoto(PhotoModel original, Uint8List editedBytes) async {
    try {
      // Overwrite the storage file
      if (original.isEncrypted) {
        // Re-encrypt
        final tempPath = p.join(_photoDirPath!, '${original.id}_temp');
        await File(tempPath).writeAsBytes(editedBytes);
        final success = await EncryptionService.encryptFile(tempPath, original.storagePath);
        await File(tempPath).delete();
        if (!success) return null;
      } else {
        await File(original.storagePath).writeAsBytes(editedBytes);
      }

      // Regenerate thumbnail
      int? width, height;
      try {
        final decoded = img.decodeImage(editedBytes);
        if (decoded != null) {
          width = decoded.width;
          height = decoded.height;
          final thumb = img.copyResize(decoded, width: 300);
          final thumbBytes = img.encodeJpg(thumb, quality: 80);
          if (original.thumbnailPath != null) {
            if (original.isEncrypted) {
              final tempThumb = p.join(_thumbDirPath!, '${original.id}_temp_thumb');
              await File(tempThumb).writeAsBytes(thumbBytes);
              await EncryptionService.encryptFile(tempThumb, original.thumbnailPath!);
              await File(tempThumb).delete();
            } else {
              await File(original.thumbnailPath!).writeAsBytes(thumbBytes);
            }
          }
        }
      } catch (_) {}

      final updated = original.copyWith(
        fileSize: editedBytes.length,
        width: width,
        height: height,
      );
      await DatabaseService.updatePhoto(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Get total storage used by the app.
  static Future<int> getTotalStorageUsed() async {
    int total = 0;
    try {
      if (_photoDirPath != null) {
        final photoDir = Directory(_photoDirPath!);
        if (await photoDir.exists()) {
          await for (final entity in photoDir.list()) {
            if (entity is File) {
              total += await entity.length();
            }
          }
        }
      }
      if (_thumbDirPath != null) {
        final thumbDir = Directory(_thumbDirPath!);
        if (await thumbDir.exists()) {
          await for (final entity in thumbDir.list()) {
            if (entity is File) {
              total += await entity.length();
            }
          }
        }
      }
      if (_vaultDirPath != null) {
        final vaultDir = Directory(_vaultDirPath!);
        if (await vaultDir.exists()) {
          await for (final entity in vaultDir.list()) {
            if (entity is File) {
              total += await entity.length();
            }
          }
        }
      }
    } catch (_) {}
    return total;
  }

  static String _getFileType(String ext) {
    switch (ext) {
      case '.jpg':
      case '.jpeg':
        return 'JPEG';
      case '.png':
        return 'PNG';
      case '.gif':
        return 'GIF';
      case '.webp':
        return 'WebP';
      case '.bmp':
        return 'BMP';
      case '.heic':
      case '.heif':
        return 'HEIC';
      default:
        return 'Image';
    }
  }
}
