import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/security/security_guard.dart';
import '../gallery/gallery_provider.dart';
import '../photo_viewer/photo_viewer_screen.dart';

class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gallery = context.watch<GalleryProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: [
          if (gallery.lockedPhotos.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${gallery.lockedPhotos.length} encrypted photo${gallery.lockedPhotos.length != 1 ? 's' : ''}'),
                  ),
                );
              },
            ),
        ],
      ),
      body: gallery.lockedPhotos.isEmpty
          ? Center(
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
                    child: const Icon(Icons.lock_rounded, size: 40, color: AppColors.primary),
                  ),
                  const SizedBox(height: 24),
                  const Text('Vault is empty', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                    'Lock a photo to move it here',
                    style: TextStyle(
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              itemCount: gallery.lockedPhotos.length,
              itemBuilder: (context, index) {
                final photo = gallery.lockedPhotos[index];
                return GestureDetector(
                  onTap: () async {
                    final guard = context.read<SecurityGuard>();
                    final canOpen = await guard.canOpenPhoto(context, isLocked: true);
                    if (canOpen && context.mounted) {
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => PhotoViewerScreen(
                          photos: gallery.lockedPhotos.toList(),
                          initialIndex: index,
                        ),
                      ));
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.15),
                          AppColors.primary.withValues(alpha: 0.08),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock_rounded, color: AppColors.primary, size: 28),
                        const SizedBox(height: 4),
                        Text(
                          photo.originalFilename,
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondaryLight),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
