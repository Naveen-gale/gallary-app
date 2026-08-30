import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:akshu_gallery/models/photo_model.dart';
import 'package:akshu_gallery/models/album_model.dart';
import 'package:akshu_gallery/models/security_settings.dart';
import 'package:akshu_gallery/services/database_service.dart';
import 'package:akshu_gallery/core/storage/photo_storage.dart';

/// Central gallery state provider.
class GalleryProvider extends ChangeNotifier {
  List<PhotoModel> _photos = [];
  List<PhotoModel> _favorites = [];
  List<PhotoModel> _lockedPhotos = [];
  List<PhotoModel> _trashedPhotos = [];
  List<AlbumModel> _albums = [];
  final Set<String> _selectedIds = {};
  bool _isSelectionMode = false;
  bool _isLoading = false;
  SortOrder _sortOrder = SortOrder.newestFirst;
  String _searchQuery = '';
  int _gridColumns = 3;

  UnmodifiableListView<PhotoModel> get photos => UnmodifiableListView(_photos);
  UnmodifiableListView<PhotoModel> get favorites => UnmodifiableListView(_favorites);
  UnmodifiableListView<PhotoModel> get lockedPhotos => UnmodifiableListView(_lockedPhotos);
  UnmodifiableListView<PhotoModel> get trashedPhotos => UnmodifiableListView(_trashedPhotos);
  UnmodifiableListView<AlbumModel> get albums => UnmodifiableListView(_albums);
  Set<String> get selectedIds => _selectedIds;
  bool get isSelectionMode => _isSelectionMode;
  bool get isLoading => _isLoading;
  SortOrder get sortOrder => _sortOrder;
  String get searchQuery => _searchQuery;
  int get gridColumns => _gridColumns;

  /// Get photos grouped by date for display.
  Map<String, List<PhotoModel>> get groupedPhotos {
    final nonLocked = _photos.where((p) => !p.isLocked).toList();
    final groups = <String, List<PhotoModel>>{};
    for (final photo in nonLocked) {
      final key = photo.displayDate;
      groups.putIfAbsent(key, () => []).add(photo);
    }
    return groups;
  }

  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    try {
      final orderBy = _getOrderBy();
      _photos = await DatabaseService.getAllPhotos(orderBy: orderBy);
      _favorites = await DatabaseService.getFavoritePhotos();
      _lockedPhotos = await DatabaseService.getLockedPhotos();
      _trashedPhotos = await DatabaseService.getTrashedPhotos();
      _albums = await DatabaseService.getAllAlbums();
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() async => await loadAll();

  // ── Sort & Search ──

  void setSortOrder(SortOrder order) {
    _sortOrder = order;
    loadAll();
  }

  void setGridColumns(int columns) {
    _gridColumns = columns.clamp(2, 5);
    notifyListeners();
  }

  Future<void> search(String query) async {
    _searchQuery = query;
    if (query.isEmpty) {
      await loadAll();
      return;
    }
    _photos = await DatabaseService.searchPhotos(query);
    notifyListeners();
  }

  // ── Selection ──

  void toggleSelection(String photoId) {
    if (_selectedIds.contains(photoId)) {
      _selectedIds.remove(photoId);
    } else {
      _selectedIds.add(photoId);
    }
    _isSelectionMode = _selectedIds.isNotEmpty;
    notifyListeners();
  }

  void selectAll() {
    _selectedIds.addAll(_photos.where((p) => !p.isLocked).map((p) => p.id));
    _isSelectionMode = true;
    notifyListeners();
  }

  void clearSelection() {
    _selectedIds.clear();
    _isSelectionMode = false;
    notifyListeners();
  }

  // ── Photo Operations ──

  Future<void> toggleFavorite(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) return;
    final photo = _photos[idx];
    final updated = photo.copyWith(isFavorite: !photo.isFavorite);
    await DatabaseService.updatePhoto(updated);
    _photos[idx] = updated;
    _favorites = await DatabaseService.getFavoritePhotos();
    notifyListeners();
  }

  Future<void> lockPhoto(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) return;
    final result = await PhotoStorage.lockPhoto(_photos[idx]);
    if (result != null) {
      _photos[idx] = result;
      _lockedPhotos = await DatabaseService.getLockedPhotos();
      notifyListeners();
    }
  }

  Future<void> unlockPhoto(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) {
      // Might be in locked photos list
      final lockedIdx = _lockedPhotos.indexWhere((p) => p.id == photoId);
      if (lockedIdx == -1) return;
      final result = await PhotoStorage.unlockPhoto(_lockedPhotos[lockedIdx]);
      if (result != null) {
        await loadAll();
      }
      return;
    }
    final result = await PhotoStorage.unlockPhoto(_photos[idx]);
    if (result != null) {
      _photos[idx] = result;
      _lockedPhotos = await DatabaseService.getLockedPhotos();
      notifyListeners();
    }
  }

  Future<void> trashPhoto(String photoId) async {
    final idx = _photos.indexWhere((p) => p.id == photoId);
    if (idx == -1) return;
    final result = await PhotoStorage.trashPhoto(_photos[idx]);
    if (result != null) {
      await loadAll();
    }
  }

  Future<void> trashSelected() async {
    for (final id in _selectedIds.toList()) {
      await trashPhoto(id);
    }
    clearSelection();
  }

  Future<void> restorePhoto(String photoId) async {
    final idx = _trashedPhotos.indexWhere((p) => p.id == photoId);
    if (idx == -1) return;
    await PhotoStorage.restorePhoto(_trashedPhotos[idx]);
    await loadAll();
  }

  Future<void> permanentlyDelete(String photoId) async {
    PhotoModel? photo;
    try {
      photo = _trashedPhotos.firstWhere((p) => p.id == photoId);
    } catch (_) {
      try {
        photo = _photos.firstWhere((p) => p.id == photoId);
      } catch (_) {
        return;
      }
    }
    await PhotoStorage.permanentlyDelete(photo);
    await loadAll();
  }

  Future<void> emptyTrash() async {
    for (final photo in _trashedPhotos) {
      await PhotoStorage.permanentlyDelete(photo);
    }
    await DatabaseService.emptyTrash();
    await loadAll();
  }

  // ── Album Operations ──

  Future<void> createAlbum(String name) async {
    final album = AlbumModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await DatabaseService.insertAlbum(album);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<void> renameAlbum(String albumId, String newName) async {
    final idx = _albums.indexWhere((a) => a.id == albumId);
    if (idx == -1) return;
    final album = _albums[idx];
    final updated = album.copyWith(name: newName, updatedAt: DateTime.now());
    await DatabaseService.updateAlbum(updated);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<void> deleteAlbum(String albumId) async {
    await DatabaseService.deleteAlbum(albumId);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<void> toggleAlbumLock(String albumId) async {
    final idx = _albums.indexWhere((a) => a.id == albumId);
    if (idx == -1) return;
    final album = _albums[idx];
    final updated = album.copyWith(isLocked: !album.isLocked, updatedAt: DateTime.now());
    await DatabaseService.updateAlbum(updated);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<void> addPhotoToAlbum(String photoId, String albumId) async {
    await DatabaseService.addPhotoToAlbum(photoId, albumId);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<void> removePhotoFromAlbum(String photoId, String albumId) async {
    await DatabaseService.removePhotoFromAlbum(photoId, albumId);
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  Future<List<PhotoModel>> getAlbumPhotos(String albumId) async {
    return await DatabaseService.getAlbumPhotos(albumId);
  }

  Future<void> addSelectedToAlbum(String albumId) async {
    for (final id in _selectedIds) {
      await DatabaseService.addPhotoToAlbum(id, albumId);
    }
    clearSelection();
    _albums = await DatabaseService.getAllAlbums();
    notifyListeners();
  }

  String _getOrderBy() {
    switch (_sortOrder) {
      case SortOrder.newestFirst:
        return 'dateAdded DESC';
      case SortOrder.oldestFirst:
        return 'dateAdded ASC';
      case SortOrder.nameAZ:
        return 'originalFilename ASC';
      case SortOrder.nameZA:
        return 'originalFilename DESC';
      case SortOrder.sizeSmallest:
        return 'fileSize ASC';
      case SortOrder.sizeLargest:
        return 'fileSize DESC';
    }
  }
}
