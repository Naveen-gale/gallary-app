import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../gallery/gallery_provider.dart';
import '../photo_viewer/photo_viewer_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gallery = context.watch<GalleryProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: gallery.favorites.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.favorite.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(Icons.favorite_outline_rounded, size: 40, color: AppColors.favorite),
                  ),
                  const SizedBox(height: 24),
                  const Text('No favorites yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                    'Tap ♥ on a photo to add it here',
                    style: TextStyle(
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: gallery.gridColumns,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              itemCount: gallery.favorites.length,
              itemBuilder: (context, index) {
                final photo = gallery.favorites[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(
                      builder: (_) => PhotoViewerScreen(
                        photos: gallery.favorites.toList(),
                        initialIndex: index,
                      ),
                    ));
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: photo.thumbnailPath != null
                            ? Image.file(File(photo.thumbnailPath!), fit: BoxFit.cover)
                            : Container(
                                color: Colors.grey.shade200,
                                child: const Icon(Icons.image_outlined, color: Colors.grey),
                              ),
                      ),
                      const Positioned(
                        bottom: 4,
                        right: 4,
                        child: Icon(Icons.favorite_rounded, color: AppColors.favorite, size: 16),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
