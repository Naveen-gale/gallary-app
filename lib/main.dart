import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/security/security_guard.dart';
import 'core/storage/photo_storage.dart';
import 'core/encryption/key_manager.dart';
import 'services/import_service.dart';
import 'features/gallery/gallery_provider.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/authentication/auth_screen.dart';
import 'features/gallery/gallery_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PhotoStorage.initialize();
  await KeyManager.generateMasterKey();

  runApp(const AkshuGalleryApp());
}

class AkshuGalleryApp extends StatefulWidget {
  const AkshuGalleryApp({super.key});

  @override
  State<AkshuGalleryApp> createState() => _AkshuGalleryAppState();
}

class _AkshuGalleryAppState extends State<AkshuGalleryApp> with WidgetsBindingObserver {
  final SecurityGuard _securityGuard = SecurityGuard();
  final GalleryProvider _galleryProvider = GalleryProvider();
  final ImportService _importService = ImportService();
  ThemeMode _themeMode = ThemeMode.system;
  bool _initialized = false;
  bool _setupComplete = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  static const MethodChannel _securityChannel = MethodChannel('com.akshu.akshu_gallery/security');

  Future<void> _init() async {
    await _securityGuard.initialize();
    _setupComplete = await KeyManager.isSetupComplete();
    _applyNativeSecurity();
    _securityGuard.addListener(_applyNativeSecurity);
    setState(() => _initialized = true);
  }

  void _applyNativeSecurity() {
    _securityChannel.invokeMethod('setSecureMode', {
      'secure': _securityGuard.settings.screenshotProtection,
    }).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _securityGuard.onAppPaused();
      // Apply screenshot protection for recent apps
      if (_securityGuard.settings.screenshotProtection) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
      }
    } else if (state == AppLifecycleState.resumed) {
      _securityGuard.onAppResumed();
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
  }

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  void _onSetupComplete() {
    setState(() => _setupComplete = true);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _securityGuard),
        ChangeNotifierProvider.value(value: _galleryProvider),
        ChangeNotifierProvider.value(value: _importService),
      ],
      child: MaterialApp(
        title: 'Akshu Gallery',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _themeMode,
        home: _buildHome(),
      ),
    );
  }

  Widget _buildHome() {
    if (!_initialized) {
      return const _SplashScreen();
    }
    if (!_setupComplete) {
      return OnboardingScreen(onComplete: _onSetupComplete);
    }
    if (_securityGuard.isLocked && _securityGuard.hasAnyAuthMethod) {
      return AuthScreen(
        onAuthenticated: () {
          setState(() {});
        },
      );
    }
    return GalleryScreen(
      onThemeChanged: _setThemeMode,
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C5CE7), Color(0xFFa29bfe)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6C5CE7).withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.photo_library_rounded, size: 40, color: Colors.white),
            ),
            const SizedBox(height: 24),
            Text(
              'Akshu Gallery',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
