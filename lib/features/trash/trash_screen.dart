import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/security/security_guard.dart';
import '../../models/photo_model.dart';
import '../gallery/gallery_provider.dart';

class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gallery = context.watch<GalleryProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        actions: [
          if (gallery.trashedPhotos.isNotEmpty)
            TextButton(
              onPressed: () => _emptyTrash(context, gallery),
              child: const Text('Empty Trash', style: TextStyle(color: AppColors.error)),
            ),
        ],
      ),
      body: gallery.trashedPhotos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.textTertiaryLight.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(Icons.delete_outline_rounded, size: 40,
                        color: isDark ? AppColors.textTertiaryDark : AppColors.textTertiaryLight),
                  ),
                  const SizedBox(height: 24),
                  const Text('Trash is empty', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                    'Deleted photos will appear here',
                    style: TextStyle(
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: gallery.trashedPhotos.length,
              itemBuilder: (context, index) {
                final photo = gallery.trashedPhotos[index];
                return _TrashItem(photo: photo);
              },
            ),
    );
  }

  void _emptyTrash(BuildContext context, GalleryProvider gallery) async {
    final guard = context.read<SecurityGuard>();
    final canDel = await guard.canDelete(context);
    if (!canDel) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty Trash?'),
        content: Text(
          '${gallery.trashedPhotos.length} photo${gallery.trashedPhotos.length != 1 ? 's' : ''} '
          'will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Empty Trash', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await gallery.emptyTrash();
    }
  }
}

class _TrashItem extends StatelessWidget {
  final PhotoModel photo;
  const _TrashItem({required this.photo});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 56,
            height: 56,
            child: photo.thumbnailPath != null && !photo.isEncrypted
                ? Image.file(File(photo.thumbnailPath!), fit: BoxFit.cover)
                : Container(
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image_outlined, color: Colors.grey),
                  ),
          ),
        ),
        title: Text(
          photo.originalFilename,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          'Deleted ${photo.trashedAt != null ? _formatDate(photo.trashedAt!) : 'recently'}',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? AppColors.textTertiaryDark : AppColors.textTertiaryLight,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.restore_rounded, color: AppColors.success),
              tooltip: 'Restore',
              onPressed: () {
                context.read<GalleryProvider>().restorePhoto(photo.id);
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error),
              tooltip: 'Delete permanently',
              onPressed: () => _confirmPermanentDelete(context),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmPermanentDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Permanently?'),
        content: const Text('This photo will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      context.read<GalleryProvider>().permanentlyDelete(photo.id);
    }
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}
