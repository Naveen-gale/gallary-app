import 'package:flutter/material.dart';
import '../../core/encryption/key_manager.dart';
import '../../core/security/security_guard.dart';
import '../../core/theme/app_colors.dart';
import '../../models/security_settings.dart';
import 'package:provider/provider.dart';
import 'package:local_auth/local_auth.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isSettingUp = false;

  // PIN setup
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _pinConfirmController = TextEditingController();
  String? _pinError;

  // Settings
  bool _enableBiometric = false;
  bool _biometricAvailable = false;

  late AnimationController _logoAnimController;
  late Animation<double> _logoScaleAnim;
  late Animation<double> _logoFadeAnim;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
    _logoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _logoScaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _logoAnimController, curve: Curves.elasticOut),
    );
    _logoFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoAnimController, curve: const Interval(0, 0.5)),
    );
    _logoAnimController.forward();
  }

  Future<void> _checkBiometric() async {
    try {
      final localAuth = LocalAuthentication();
      final canCheck = await localAuth.canCheckBiometrics;
      final supported = await localAuth.isDeviceSupported();
      setState(() => _biometricAvailable = canCheck || supported);
    } catch (_) {
      setState(() => _biometricAvailable = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pinController.dispose();
    _pinConfirmController.dispose();
    _logoAnimController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _completeSetup() async {
    // Validate PIN
    if (_pinController.text.length < 4) {
      setState(() => _pinError = 'PIN must be at least 4 digits');
      return;
    }
    if (_pinController.text != _pinConfirmController.text) {
      setState(() => _pinError = 'PINs do not match');
      return;
    }

    setState(() => _isSettingUp = true);

    try {
      // Save PIN
      await KeyManager.setPin(_pinController.text);

      // Save settings
      final guard = context.read<SecurityGuard>();
      await guard.saveSettings(SecuritySettings(
        pinEnabled: true,
        biometricEnabled: _enableBiometric && _biometricAvailable,
        authMode: AuthMode.lockedOnly,
        autoLockDuration: AutoLockDuration.oneMinute,
        requireAuthForSecuritySettings: true,
        screenshotProtection: true,
      ));

      await KeyManager.setSetupComplete();

      // Authenticate immediately after setup
      guard.lock();

      if (mounted) widget.onComplete();
    } catch (e) {
      setState(() {
        _isSettingUp = false;
        _pinError = 'Setup failed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          onPageChanged: (i) => setState(() => _currentPage = i),
          children: [
            _buildWelcomePage(isDark),
            _buildPrivacyPage(isDark),
            _buildSecuritySetupPage(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomePage(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          AnimatedBuilder(
            animation: _logoAnimController,
            builder: (context, child) {
              return Opacity(
                opacity: _logoFadeAnim.value,
                child: Transform.scale(
                  scale: _logoScaleAnim.value,
                  child: child,
                ),
              );
            },
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C5CE7), Color(0xFFa29bfe)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.4),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: const Icon(Icons.photo_library_rounded, size: 56, color: Colors.white),
            ),
          ),
          const SizedBox(height: 40),
          Text(
            'Welcome to',
            style: TextStyle(
              fontSize: 18,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Akshu Gallery',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Your photos. Your privacy.',
            style: TextStyle(
              fontSize: 16,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
              fontStyle: FontStyle.italic,
            ),
          ),
          const Spacer(flex: 3),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextPage,
              child: const Text('Get Started'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildPrivacyPage(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(Icons.shield_rounded, size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 32),
          const Text(
            'Privacy First',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Text(
            'Your photos never leave your device.\nEncrypted storage, biometric protection, and no cloud sync.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 1.5,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 40),
          _buildFeatureRow(Icons.lock_rounded, 'AES-256 Encryption'),
          const SizedBox(height: 16),
          _buildFeatureRow(Icons.fingerprint_rounded, 'Biometric Authentication'),
          const SizedBox(height: 16),
          _buildFeatureRow(Icons.cloud_off_rounded, 'Fully Offline'),
          const SizedBox(height: 16),
          _buildFeatureRow(Icons.visibility_off_rounded, 'Screenshot Protection'),
          const Spacer(flex: 3),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextPage,
              child: const Text('Set Up Security'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 16),
        Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildSecuritySetupPage(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text(
            'Set Up Security',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Create a PIN to protect your gallery',
            style: TextStyle(
              fontSize: 16,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 40),

          // PIN input
          const Text('Create PIN', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            decoration: InputDecoration(
              hintText: 'Enter 4-6 digit PIN',
              counterText: '',
              errorText: _pinError,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
            ),
            onChanged: (_) => setState(() => _pinError = null),
          ),
          const SizedBox(height: 16),
          const Text('Confirm PIN', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _pinConfirmController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            decoration: const InputDecoration(
              hintText: 'Confirm your PIN',
              counterText: '',
              prefixIcon: Icon(Icons.lock_outline_rounded),
            ),
          ),

          if (_biometricAvailable) ...[
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariantLight,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.fingerprint_rounded, size: 28, color: AppColors.primary),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Biometric Unlock', style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('Use fingerprint or face to unlock',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _enableBiometric,
                    onChanged: (v) => setState(() => _enableBiometric = v),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 48),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSettingUp ? null : _completeSetup,
              child: _isSettingUp
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Complete Setup'),
            ),
          ),
        ],
      ),
    );
  }
}
