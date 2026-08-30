import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/photo_model.dart';
import '../core/storage/photo_storage.dart';

/// Manages photo import from device picker.
class ImportService extends ChangeNotifier {
  final ImagePicker _picker = ImagePicker();
  bool _isImporting = false;
  int _importProgress = 0;
  int _importTotal = 0;

  bool get isImporting => _isImporting;
  int get importProgress => _importProgress;
  int get importTotal => _importTotal;

  /// Pick and import a single photo.
  Future<PhotoModel?> importSingle() async {
    try {
      final xFile = await _picker.pickImage(source: ImageSource.gallery);
      if (xFile == null) return null;

      _isImporting = true;
      _importTotal = 1;
      _importProgress = 0;
      notifyListeners();

      final photo = await PhotoStorage.importPhoto(xFile.path);

      _importProgress = 1;
      _isImporting = false;
      notifyListeners();

      return photo;
    } catch (_) {
      _isImporting = false;
      notifyListeners();
      return null;
    }
  }

  /// Pick and import multiple photos.
  Future<List<PhotoModel>> importMultiple() async {
    try {
      final xFiles = await _picker.pickMultiImage();
      if (xFiles.isEmpty) return [];

      _isImporting = true;
      _importTotal = xFiles.length;
      _importProgress = 0;
      notifyListeners();

      final photos = <PhotoModel>[];
      for (final xFile in xFiles) {
        final photo = await PhotoStorage.importPhoto(xFile.path);
        if (photo != null) photos.add(photo);
        _importProgress++;
        notifyListeners();
      }

      _isImporting = false;
      notifyListeners();
      return photos;
    } catch (_) {
      _isImporting = false;
      notifyListeners();
      return [];
    }
  }
}
