import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/security/security_guard.dart';
import '../../models/album_model.dart';
import '../../models/photo_model.dart';
import '../gallery/gallery_provider.dart';
import '../photo_viewer/photo_viewer_screen.dart';

class AlbumsScreen extends StatelessWidget {
  const AlbumsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gallery = context.watch<GalleryProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Albums')),
      body: gallery.albums.isEmpty
          ? _buildEmptyState(isDark)
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.85,
              ),
              itemCount: gallery.albums.length,
              itemBuilder: (context, index) {
                final album = gallery.albums[index];
                return _AlbumCard(album: album);
              },
            ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'create_album',
        onPressed: () => _createAlbum(context),
        child: const Icon(Icons.create_new_folder_rounded),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(Icons.photo_album_outlined, size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 24),
          const Text('No albums yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('Tap + to create your first album',
            style: TextStyle(
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }

  void _createAlbum(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Album'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Album name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                context.read<GalleryProvider>().createAlbum(controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  final AlbumModel album;
  const _AlbumCard({required this.album});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () async {
        if (album.isLocked) {
          final guard = context.read<SecurityGuard>();
          final canOpen = await guard.canOpenLockedAlbum(context);
          if (!canOpen) return;
        }
        if (!context.mounted) return;
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => AlbumDetailScreen(album: album),
        ));
      },
      onLongPress: () => _showAlbumOptions(context),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.cardLight,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Center(
                  child: Icon(
                    album.isLocked ? Icons.lock_rounded : Icons.photo_album_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          album.name,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (album.isLocked)
                        const Icon(Icons.lock_rounded, size: 14, color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${album.photoCount} photo${album.photoCount != 1 ? 's' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAlbumOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4, decoration: BoxDecoration(
              color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2),
            )),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () {
                Navigator.pop(ctx);
                _renameAlbum(context);
              },
            ),
            ListTile(
              leading: Icon(album.isLocked ? Icons.lock_open_rounded : Icons.lock_rounded),
              title: Text(album.isLocked ? 'Unlock Album' : 'Lock Album'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<GalleryProvider>().toggleAlbumLock(album.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
              title: const Text('Delete Album', style: TextStyle(color: AppColors.error)),
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Delete Album?'),
                    content: const Text('Photos in this album will not be deleted.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      TextButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Delete', style: TextStyle(color: AppColors.error)),
                      ),
                    ],
                  ),
                );
                if (confirm == true && context.mounted) {
                  context.read<GalleryProvider>().deleteAlbum(album.id);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _renameAlbum(BuildContext context) {
    final controller = TextEditingController(text: album.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Album'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Album name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                context.read<GalleryProvider>().renameAlbum(album.id, controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
  }
}

class AlbumDetailScreen extends StatefulWidget {
  final AlbumModel album;
  const AlbumDetailScreen({super.key, required this.album});

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  List<PhotoModel> _albumPhotos = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final photos = await context.read<GalleryProvider>().getAlbumPhotos(widget.album.id);
    setState(() {
      _albumPhotos = photos;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.album.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_rounded),
            tooltip: 'Add photos',
            onPressed: () => _addPhotos(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _albumPhotos.isEmpty
              ? const Center(child: Text('No photos in this album'))
              : GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                  ),
                  itemCount: _albumPhotos.length,
                  itemBuilder: (context, index) {
                    final photo = _albumPhotos[index];
                    return GestureDetector(
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(
                          builder: (_) => PhotoViewerScreen(
                            photos: _albumPhotos,
                            initialIndex: index,
                          ),
                        ));
                      },
                      onLongPress: () => _removeFromAlbum(context, photo),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: photo.thumbnailPath != null
                            ? Image.file(File(photo.thumbnailPath!), fit: BoxFit.cover)
                            : Container(
                                color: Colors.grey.shade200,
                                child: const Icon(Icons.image_outlined, color: Colors.grey),
                              ),
                      ),
                    );
                  },
                ),
    );
  }

  void _addPhotos(BuildContext context) {
    final gallery = context.read<GalleryProvider>();
    final available = gallery.photos.where((p) =>
        !p.isLocked && !_albumPhotos.any((ap) => ap.id == p.id)).toList();

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No photos available to add')),
      );
      return;
    }

    final selected = <String>{};
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Add Photos'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3,
              ),
              itemCount: available.length,
              itemBuilder: (context, index) {
                final photo = available[index];
                final isSelected = selected.contains(photo.id);
                return GestureDetector(
                  onTap: () {
                    setModalState(() {
                      if (isSelected) {
                        selected.remove(photo.id);
                      } else {
                        selected.add(photo.id);
                      }
                    });
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: photo.thumbnailPath != null
                            ? Image.file(File(photo.thumbnailPath!), fit: BoxFit.cover)
                            : Container(color: Colors.grey.shade200),
                      ),
                      if (isSelected)
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: AppColors.primary.withValues(alpha: 0.3),
                            border: Border.all(color: AppColors.primary, width: 3),
                          ),
                          child: const Icon(Icons.check_circle, color: Colors.white),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
              onPressed: () async {
                for (final id in selected) {
                  await gallery.addPhotoToAlbum(id, widget.album.id);
                }
                Navigator.pop(ctx);
                _load();
              },
              child: Text('Add ${selected.length}'),
            ),
          ],
        ),
      ),
    );
  }

  void _removeFromAlbum(BuildContext context, PhotoModel photo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove from album?'),
        content: const Text('The photo will not be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              await context.read<GalleryProvider>().removePhotoFromAlbum(
                photo.id, widget.album.id);
              Navigator.pop(ctx);
              _load();
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }
}
