import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_colors.dart';
import '../../core/security/security_guard.dart';
import '../../core/storage/photo_storage.dart';
import '../../models/photo_model.dart';

import '../gallery/gallery_provider.dart';
import '../photo_editor/photo_editor_screen.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<PhotoModel> photos;
  final int initialIndex;

  const PhotoViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  bool _showControls = true;
  final Map<String, Uint8List?> _decryptedCache = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _decryptedCache.clear();
    super.dispose();
  }

  PhotoModel get _currentPhoto => widget.photos[_currentIndex];

  Future<Uint8List?> _getPhotoBytes(PhotoModel photo) async {
    if (_decryptedCache.containsKey(photo.id)) return _decryptedCache[photo.id];
    final bytes = await PhotoStorage.getPhotoBytes(photo);
    _decryptedCache[photo.id] = bytes;
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _showControls = !_showControls),
        child: Stack(
          children: [
            // Photo gallery with swipe
            PhotoViewGallery.builder(
              scrollPhysics: const BouncingScrollPhysics(),
              pageController: _pageController,
              itemCount: widget.photos.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              builder: (context, index) {
                final photo = widget.photos[index];
                if (photo.isEncrypted) {
                  return PhotoViewGalleryPageOptions.customChild(
                    child: FutureBuilder<Uint8List?>(
                      future: _getPhotoBytes(photo),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator(color: Colors.white));
                        }
                        if (snapshot.data == null) {
                          return const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.error_outline, color: Colors.white54, size: 48),
                                SizedBox(height: 16),
                                Text('Failed to decrypt photo', style: TextStyle(color: Colors.white54)),
                              ],
                            ),
                          );
                        }
                        return PhotoView(
                          imageProvider: MemoryImage(snapshot.data!),
                          minScale: PhotoViewComputedScale.contained,
                          maxScale: PhotoViewComputedScale.covered * 3,
                          heroAttributes: PhotoViewHeroAttributes(tag: photo.id),
                        );
                      },
                    ),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 3,
                  );
                }
                return PhotoViewGalleryPageOptions(
                  imageProvider: FileImage(File(photo.storagePath)),
                  minScale: PhotoViewComputedScale.contained,
                  maxScale: PhotoViewComputedScale.covered * 3,
                  heroAttributes: PhotoViewHeroAttributes(tag: photo.id),
                );
              },
              loadingBuilder: (context, event) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),

            // Top bar
            AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black54, Colors.transparent],
                  ),
                ),
                child: SafeArea(
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Spacer(),
                      Text(
                        '${_currentIndex + 1} / ${widget.photos.length}',
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
                        onPressed: () => _showPhotoInfo(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom action bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black54, Colors.transparent],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ActionButton(
                          icon: _currentPhoto.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_outline_rounded,
                          label: 'Favorite',
                          color: _currentPhoto.isFavorite ? AppColors.favorite : Colors.white,
                          onTap: () => _toggleFavorite(),
                        ),
                        _ActionButton(
                          icon: Icons.share_rounded,
                          label: 'Share',
                          onTap: () => _sharePhoto(context),
                        ),
                        _ActionButton(
                          icon: Icons.edit_rounded,
                          label: 'Edit',
                          onTap: () => _editPhoto(context),
                        ),
                        _ActionButton(
                          icon: _currentPhoto.isLocked
                              ? Icons.lock_open_rounded
                              : Icons.lock_rounded,
                          label: _currentPhoto.isLocked ? 'Unlock' : 'Lock',
                          onTap: () => _toggleLock(context),
                        ),
                        _ActionButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          onTap: () => _deletePhoto(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleFavorite() {
    final gallery = context.read<GalleryProvider>();
    gallery.toggleFavorite(_currentPhoto.id);
    setState(() {});
  }

  Future<void> _sharePhoto(BuildContext context) async {
    final guard = context.read<SecurityGuard>();
    final canShare = await guard.canShare(context);
    if (!canShare) return;

    try {
      if (_currentPhoto.isEncrypted) {
        final bytes = await _getPhotoBytes(_currentPhoto);
        if (bytes == null) return;
        // Write to temp file for sharing
        final tempDir = Directory.systemTemp;
        final tempFile = File('${tempDir.path}/${_currentPhoto.originalFilename}');
        await tempFile.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(tempFile.path)]);
        // Clean up temp file after a delay
        Future.delayed(const Duration(seconds: 30), () { tempFile.delete().ignore(); });
      } else {
        await Share.shareXFiles([XFile(_currentPhoto.storagePath)]);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to share photo')),
        );
      }
    }
  }

  Future<void> _editPhoto(BuildContext context) async {
    final guard = context.read<SecurityGuard>();
    final canEdit = await guard.canEdit(context);
    if (!canEdit) return;

    Uint8List? bytes;
    if (_currentPhoto.isEncrypted) {
      bytes = await _getPhotoBytes(_currentPhoto);
    } else {
      bytes = await File(_currentPhoto.storagePath).readAsBytes();
    }
    if (bytes == null) return;

    if (!mounted) return;
    final result = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoEditorScreen(imageBytes: bytes!, photo: _currentPhoto),
      ),
    );

    if (result != null) {
      final gallery = context.read<GalleryProvider>();
      await PhotoStorage.saveEditedPhoto(_currentPhoto, result);
      await gallery.refresh();
      _decryptedCache.remove(_currentPhoto.id);
      setState(() {});
    }
  }

  Future<void> _toggleLock(BuildContext context) async {
    final gallery = context.read<GalleryProvider>();
    if (_currentPhoto.isLocked) {
      await gallery.unlockPhoto(_currentPhoto.id);
    } else {
      await gallery.lockPhoto(_currentPhoto.id);
    }
    await gallery.refresh();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _deletePhoto(BuildContext context) async {
    final guard = context.read<SecurityGuard>();
    final canDel = await guard.canDelete(context);
    if (!canDel) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: const Text('This photo will be moved to trash.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final gallery = context.read<GalleryProvider>();
      await gallery.trashPhoto(_currentPhoto.id);
      if (mounted) Navigator.pop(context);
    }
  }

  void _showPhotoInfo(BuildContext context) {
    final photo = _currentPhoto;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(
                color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2),
              )),
            ),
            const SizedBox(height: 20),
            const Text('Photo Information',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            _infoRow('Filename', photo.originalFilename),
            _infoRow('Type', photo.fileType),
            _infoRow('Size', photo.fileSizeFormatted),
            if (photo.width != null && photo.height != null)
              _infoRow('Resolution', '${photo.width} × ${photo.height}'),
            _infoRow('Date Added', _formatDate(photo.dateAdded)),
            if (photo.dateTaken != null)
              _infoRow('Date Taken', _formatDate(photo.dateTaken!)),
            _infoRow('Status', photo.isLocked ? 'Locked & Encrypted' : 'Normal'),
            _infoRow('Favorite', photo.isFavorite ? 'Yes' : 'No'),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(
              color: AppColors.textSecondaryLight,
              fontSize: 14,
            )),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            )),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
