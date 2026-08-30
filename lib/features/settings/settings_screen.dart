import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:akshu_gallery/core/theme/app_colors.dart';
import 'package:akshu_gallery/core/security/security_guard.dart';
import 'package:akshu_gallery/core/encryption/key_manager.dart';
import 'package:akshu_gallery/core/storage/photo_storage.dart';
import 'package:akshu_gallery/models/security_settings.dart';
import 'package:akshu_gallery/services/database_service.dart';
import 'package:akshu_gallery/features/gallery/gallery_provider.dart';

class SettingsScreen extends StatefulWidget {
  final ValueChanged<ThemeMode>? onThemeChanged;
  const SettingsScreen({super.key, this.onThemeChanged});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _totalPhotos = 0;
  int _trashCount = 0;
  int _storageUsed = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final total = await DatabaseService.getPhotoCount();
    final trash = await DatabaseService.getTrashCount();
    final storage = await PhotoStorage.getTotalStorageUsed();
    setState(() {
      _totalPhotos = total;
      _trashCount = trash;
      _storageUsed = storage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final guard = context.watch<SecurityGuard>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // ── Security ──
          _buildSectionHeader('Security'),
          _buildTile(
            icon: Icons.pin_outlined,
            title: 'Change PIN',
            onTap: () => _changePin(context, guard),
          ),
          _buildTile(
            icon: Icons.fingerprint_rounded,
            title: 'Biometric Unlock',
            trailing: Switch(
              value: guard.settings.biometricEnabled,
              onChanged: guard.biometricsAvailable
                  ? (v) async {
                      final canChange = await guard.canChangeSecuritySettings(context);
                      if (canChange) {
                        guard.saveSettings(guard.settings.copyWith(biometricEnabled: v));
                      }
                    }
                  : null,
            ),
          ),
          _buildTile(
            icon: Icons.security_rounded,
            title: 'Authentication Mode',
            subtitle: _authModeLabel(guard.settings.authMode),
            onTap: () => _selectAuthMode(context, guard),
          ),
          _buildTile(
            icon: Icons.timer_rounded,
            title: 'Auto-Lock',
            subtitle: guard.settings.autoLockDuration.label,
            onTap: () => _selectAutoLock(context, guard),
          ),
          _buildTile(
            icon: Icons.screenshot_monitor_rounded,
            title: 'Screenshot Protection',
            trailing: Switch(
              value: guard.settings.screenshotProtection,
              onChanged: (v) {
                guard.saveSettings(guard.settings.copyWith(screenshotProtection: v));
              },
            ),
          ),

          // ── Auth Rules ──
          _buildSectionHeader('Authentication Rules'),
          _buildTile(
            icon: Icons.share_outlined,
            title: 'Require auth for sharing',
            trailing: Switch(
              value: guard.settings.requireAuthForShare,
              onChanged: (v) => guard.saveSettings(guard.settings.copyWith(requireAuthForShare: v)),
            ),
          ),
          _buildTile(
            icon: Icons.delete_outlined,
            title: 'Require auth for deleting',
            trailing: Switch(
              value: guard.settings.requireAuthForDelete,
              onChanged: (v) => guard.saveSettings(guard.settings.copyWith(requireAuthForDelete: v)),
            ),
          ),
          _buildTile(
            icon: Icons.file_download_outlined,
            title: 'Require auth for exporting',
            trailing: Switch(
              value: guard.settings.requireAuthForExport,
              onChanged: (v) => guard.saveSettings(guard.settings.copyWith(requireAuthForExport: v)),
            ),
          ),
          _buildTile(
            icon: Icons.edit_outlined,
            title: 'Require auth for editing',
            trailing: Switch(
              value: guard.settings.requireAuthForEdit,
              onChanged: (v) => guard.saveSettings(guard.settings.copyWith(requireAuthForEdit: v)),
            ),
          ),
          _buildTile(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Require auth for security settings',
            trailing: Switch(
              value: guard.settings.requireAuthForSecuritySettings,
              onChanged: (v) => guard.saveSettings(guard.settings.copyWith(requireAuthForSecuritySettings: v)),
            ),
          ),

          // ── Gallery ──
          _buildSectionHeader('Gallery'),
          _buildTile(
            icon: Icons.grid_view_rounded,
            title: 'Grid Columns',
            subtitle: '${context.read<GalleryProvider>().gridColumns} columns',
            onTap: () => _selectGridSize(context),
          ),
          _buildTile(
            icon: Icons.palette_outlined,
            title: 'Theme',
            onTap: () => _selectTheme(context),
          ),

          // ── About ──
          _buildSectionHeader('About'),
          _buildTile(
            icon: Icons.info_outline_rounded,
            title: 'Akshu Gallery',
            subtitle: 'Version 1.0.0',
          ),
          _buildTile(
            icon: Icons.photo_outlined,
            title: 'Photos',
            subtitle: '$_totalPhotos photos, $_trashCount in trash',
          ),
          _buildTile(
            icon: Icons.storage_rounded,
            title: 'Storage Used',
            subtitle: _formatSize(_storageUsed),
          ),
          _buildTile(
            icon: Icons.shield_outlined,
            title: 'Security Status',
            subtitle: _getSecurityStatus(guard),
          ),
          _buildTile(
            icon: Icons.favorite_outline_rounded,
            title: 'About',
            subtitle: 'Your photos. Your privacy.',
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(title, style: const TextStyle(fontSize: 15)),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 13)) : null,
      trailing: trailing,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    );
  }

  String _authModeLabel(AuthMode mode) {
    switch (mode) {
      case AuthMode.everyPhoto: return 'Every photo';
      case AuthMode.lockedOnly: return 'Locked photos only';
      case AuthMode.sensitiveActions: return 'Sensitive actions only';
      case AuthMode.afterTimeout: return 'After timeout';
      case AuthMode.maxSecurity: return 'Maximum security';
    }
  }

  void _selectAuthMode(BuildContext context, SecurityGuard guard) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Authentication Mode', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            ...AuthMode.values.map((mode) => ListTile(
              leading: Icon(
                guard.settings.authMode == mode ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: guard.settings.authMode == mode ? AppColors.primary : null,
              ),
              title: Text(_authModeLabel(mode)),
              onTap: () {
                guard.saveSettings(guard.settings.copyWith(authMode: mode));
                Navigator.pop(ctx);
              },
            )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _selectAutoLock(BuildContext context, SecurityGuard guard) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Auto-Lock', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            ...AutoLockDuration.values.map((duration) => ListTile(
              leading: Icon(
                guard.settings.autoLockDuration == duration
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: guard.settings.autoLockDuration == duration ? AppColors.primary : null,
              ),
              title: Text(duration.label),
              onTap: () {
                guard.saveSettings(guard.settings.copyWith(autoLockDuration: duration));
                Navigator.pop(ctx);
              },
            )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _changePin(BuildContext context, SecurityGuard guard) async {
    final canChange = await guard.canChangeSecuritySettings(context);
    if (!canChange) return;

    if (!context.mounted) return;
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: 'Current PIN',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newController,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: 'New PIN',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmController,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: 'Confirm new PIN',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final valid = await KeyManager.verifyPin(currentController.text);
              if (!valid) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Current PIN is incorrect')),
                  );
                }
                return;
              }
              if (newController.text.length < 4) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('PIN must be at least 4 digits')),
                  );
                }
                return;
              }
              if (newController.text != confirmController.text) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('PINs do not match')),
                  );
                }
                return;
              }
              await KeyManager.setPin(newController.text);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('PIN changed successfully')),
                );
              }
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }

  void _selectGridSize(BuildContext context) {
    final gallery = context.read<GalleryProvider>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Grid Columns', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            for (final cols in [2, 3, 4, 5])
              ListTile(
                leading: Icon(
                  gallery.gridColumns == cols ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: gallery.gridColumns == cols ? AppColors.primary : null,
                ),
                title: Text('$cols columns'),
                onTap: () {
                  gallery.setGridColumns(cols);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _selectTheme(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Theme', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ),
            ListTile(
              leading: const Icon(Icons.brightness_auto_rounded),
              title: const Text('System'),
              onTap: () {
                widget.onThemeChanged?.call(ThemeMode.system);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.light_mode_rounded),
              title: const Text('Light'),
              onTap: () {
                widget.onThemeChanged?.call(ThemeMode.light);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.dark_mode_rounded),
              title: const Text('Dark'),
              onTap: () {
                widget.onThemeChanged?.call(ThemeMode.dark);
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _getSecurityStatus(SecurityGuard guard) {
    final parts = <String>[];
    if (guard.settings.pinEnabled) parts.add('PIN');
    if (guard.settings.biometricEnabled) parts.add('Biometric');
    if (guard.settings.screenshotProtection) parts.add('Screenshot Protection');
    return parts.isEmpty ? 'No security configured' : parts.join(' • ');
  }
}
