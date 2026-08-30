import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/security/security_guard.dart';
import '../../core/storage/photo_storage.dart';
import '../../models/photo_model.dart';
import '../../models/security_settings.dart';
import '../../services/import_service.dart';
import 'gallery_provider.dart';
import '../photo_viewer/photo_viewer_screen.dart';
import '../albums/albums_screen.dart';
import '../favorites/favorites_screen.dart';
import '../trash/trash_screen.dart';
import '../locked_vault/vault_screen.dart';
import '../settings/settings_screen.dart';

class GalleryScreen extends StatefulWidget {
  final ValueChanged<ThemeMode>? onThemeChanged;
  const GalleryScreen({super.key, this.onThemeChanged});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPhotos();
    });
  }

  Future<void> _loadPhotos() async {
    await context.read<GalleryProvider>().loadAll();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentTab,
        children: [
          _PhotosTab(onThemeChanged: widget.onThemeChanged),
          const AlbumsScreen(),
          const FavoritesScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (i) => setState(() => _currentTab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library_rounded),
            label: 'Photos',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_album_outlined),
            selectedIcon: Icon(Icons.photo_album_rounded),
            label: 'Albums',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Favorites',
          ),
        ],
      ),
    );
  }
}

class _PhotosTab extends StatelessWidget {
  final ValueChanged<ThemeMode>? onThemeChanged;
  const _PhotosTab({this.onThemeChanged});

  @override
  Widget build(BuildContext context) {
    final gallery = context.watch<GalleryProvider>();
    final guard = context.read<SecurityGuard>();
    final importService = context.read<ImportService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: gallery.isSelectionMode
            ? Text('${gallery.selectedIds.length} selected')
            : const Text('Akshu Gallery'),
        leading: gallery.isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: gallery.clearSelection,
              )
            : null,
        actions: [
          if (gallery.isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all_rounded),
              tooltip: 'Select all',
              onPressed: gallery.selectAll,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Delete selected',
              onPressed: () async {
                final canDel = await guard.canDelete(context);
                if (canDel) {
                  final confirm = await _confirmDelete(context, gallery.selectedIds.length);
                  if (confirm == true) {
                    await gallery.trashSelected();
                  }
                }
              },
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.search_rounded),
              tooltip: 'Search',
              onPressed: () => _showSearch(context),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                switch (value) {
                  case 'vault':
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const VaultScreen()));
                    break;
                  case 'trash':
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const TrashScreen()));
                    break;
                  case 'settings':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SettingsScreen(onThemeChanged: onThemeChanged),
                      ),
                    );
                    break;
                  case 'sort':
                    _showSortOptions(context);
                    break;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'sort', child: ListTile(
                  leading: Icon(Icons.sort_rounded), title: Text('Sort'),
                  contentPadding: EdgeInsets.zero, dense: true,
                )),
                const PopupMenuItem(value: 'vault', child: ListTile(
                  leading: Icon(Icons.lock_rounded), title: Text('Vault'),
                  contentPadding: EdgeInsets.zero, dense: true,
                )),
                const PopupMenuItem(value: 'trash', child: ListTile(
                  leading: Icon(Icons.delete_outline_rounded), title: Text('Trash'),
                  contentPadding: EdgeInsets.zero, dense: true,
                )),
                const PopupMenuItem(value: 'settings', child: ListTile(
                  leading: Icon(Icons.settings_outlined), title: Text('Settings'),
                  contentPadding: EdgeInsets.zero, dense: true,
                )),
              ],
            ),
          ],
        ],
      ),
      body: gallery.isLoading
          ? const Center(child: CircularProgressIndicator())
          : gallery.photos.isEmpty
              ? _buildEmptyState(isDark)
              : RefreshIndicator(
                  onRefresh: gallery.refresh,
                  child: _buildPhotoGrid(context, gallery, guard),
                ),
      floatingActionButton: gallery.isSelectionMode
          ? null
          : FloatingActionButton(
              onPressed: () => _importPhotos(context, importService, gallery),
              tooltip: 'Import Photos',
              child: const Icon(Icons.add_photo_alternate_rounded),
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
            child: const Icon(
              Icons.add_photo_alternate_outlined,
              size: 40,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'No photos yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + to import your first photo',
            style: TextStyle(
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGrid(BuildContext context, GalleryProvider gallery, SecurityGuard guard) {
    final grouped = gallery.groupedPhotos;
    final dateKeys = grouped.keys.toList();

    return CustomScrollView(
      slivers: [
        // Import progress
        if (context.watch<ImportService>().isImporting)
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'Importing ${context.watch<ImportService>().importProgress}/${context.watch<ImportService>().importTotal}...',
                  ),
                ],
              ),
            ),
          ),

        for (final dateKey in dateKeys) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                dateKey,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: gallery.gridColumns,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final photo = grouped[dateKey]![index];
                  return _PhotoTile(
                    photo: photo,
                    isSelected: gallery.selectedIds.contains(photo.id),
                    isSelectionMode: gallery.isSelectionMode,
                    onTap: () async {
                      if (gallery.isSelectionMode) {
                        gallery.toggleSelection(photo.id);
                      } else {
                        final canOpen = await guard.canOpenPhoto(context, isLocked: photo.isLocked);
                        if (canOpen && context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PhotoViewerScreen(
                                photos: gallery.photos.where((p) => !p.isLocked).toList(),
                                initialIndex: gallery.photos.where((p) => !p.isLocked).toList().indexOf(photo),
                              ),
                            ),
                          );
                        }
                      }
                    },
                    onLongPress: () {
                      gallery.toggleSelection(photo.id);
                    },
                  );
                },
                childCount: grouped[dateKey]!.length,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Future<void> _importPhotos(BuildContext context, ImportService importService, GalleryProvider gallery) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4, decoration: BoxDecoration(
              color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2),
            )),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Import Single Photo'),
              onTap: () => Navigator.pop(context, 'single'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Import Multiple Photos'),
              onTap: () => Navigator.pop(context, 'multiple'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (result == null) return;

    if (result == 'single') {
      await importService.importSingle();
    } else {
      await importService.importMultiple();
    }
    await gallery.refresh();
  }

  void _showSearch(BuildContext context) {
    showSearch(
      context: context,
      delegate: _PhotoSearchDelegate(),
    );
  }

  void _showSortOptions(BuildContext context) {
    final gallery = context.read<GalleryProvider>();
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4, decoration: BoxDecoration(
              color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2),
            )),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sort By', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            ...SortOrder.values.map((order) => ListTile(
              leading: Icon(
                gallery.sortOrder == order ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: gallery.sortOrder == order ? AppColors.primary : null,
              ),
              title: Text(order.label),
              onTap: () {
                gallery.setSortOrder(order);
                Navigator.pop(context);
              },
            )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context, int count) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: Text('$count photo${count > 1 ? 's' : ''} will be moved to trash.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  final PhotoModel photo;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _PhotoTile({
    required this.photo,
    required this.isSelected,
    required this.isSelectionMode,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: photo.isLocked
                ? _buildLockedPlaceholder()
                : photo.thumbnailPath != null
                    ? _ThumbnailImage(photo: photo)
                    : Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.image_outlined, color: Colors.grey),
                      ),
          ),

          // Favorite indicator
          if (photo.isFavorite && !photo.isLocked)
            const Positioned(
              bottom: 4,
              right: 4,
              child: Icon(Icons.favorite_rounded, color: AppColors.favorite, size: 16),
            ),

          // Lock indicator
          if (photo.isLocked)
            Positioned(
              bottom: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.lock_rounded, color: Colors.white, size: 12),
              ),
            ),

          // Selection overlay
          if (isSelectionMode)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.7),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : Colors.white,
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                    : null,
              ),
            ),

          if (isSelected)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: AppColors.primary, width: 3),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLockedPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primary.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.lock_rounded, color: AppColors.primary, size: 28),
      ),
    );
  }
}

class _ThumbnailImage extends StatefulWidget {
  final PhotoModel photo;
  const _ThumbnailImage({required this.photo});

  @override
  State<_ThumbnailImage> createState() => _ThumbnailImageState();
}

class _ThumbnailImageState extends State<_ThumbnailImage> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.photo.isEncrypted) {
      final bytes = await PhotoStorage.getThumbnailBytes(widget.photo);
      if (mounted) setState(() { _bytes = bytes; _loading = false; });
    } else {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(color: Colors.grey.shade200);
    }
    if (widget.photo.isEncrypted && _bytes != null) {
      return Image.memory(_bytes!, fit: BoxFit.cover, gaplessPlayback: true);
    }
    if (widget.photo.thumbnailPath != null) {
      return Image.file(
        File(widget.photo.thumbnailPath!),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.grey.shade200,
          child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
        ),
      );
    }
    return Container(
      color: Colors.grey.shade200,
      child: const Icon(Icons.image_outlined, color: Colors.grey),
    );
  }
}

class _PhotoSearchDelegate extends SearchDelegate<String?> {
  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () => query = '',
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
    if (query.isEmpty) {
      return const Center(child: Text('Search your photos by name'));
    }
    final gallery = context.read<GalleryProvider>();
    gallery.search(query);
    return Consumer<GalleryProvider>(
      builder: (context, gallery, _) {
        final results = gallery.photos.where((p) =>
            !p.isLocked &&
            (p.filename.toLowerCase().contains(query.toLowerCase()) ||
             p.originalFilename.toLowerCase().contains(query.toLowerCase())));
        if (results.isEmpty) {
          return const Center(child: Text('No results found'));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3,
          ),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final photo = results.elementAt(index);
            return GestureDetector(
              onTap: () {
                close(context, null);
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => PhotoViewerScreen(
                    photos: [photo],
                    initialIndex: 0,
                  ),
                ));
              },
              child: photo.thumbnailPath != null
                  ? Image.file(File(photo.thumbnailPath!), fit: BoxFit.cover)
                  : Container(color: Colors.grey.shade200, child: const Icon(Icons.image)),
            );
          },
        );
      },
    );
  }
}
