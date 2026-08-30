import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/security/security_guard.dart';
import '../../core/encryption/key_manager.dart';
import '../../core/security/failed_attempt_tracker.dart';
import '../../core/theme/app_colors.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  const AuthScreen({super.key, required this.onAuthenticated});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  String _pin = '';
  String? _error;
  bool _isVerifying = false;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();

    // Try biometric on launch
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final guard = context.read<SecurityGuard>();
    if (guard.settings.biometricEnabled && guard.biometricsAvailable) {
      final success = await guard.authenticate(context, reason: 'Unlock Akshu Gallery');
      if (success && mounted) {
        widget.onAuthenticated();
      }
    }
  }

  void _onDigit(String digit) {
    if (_pin.length >= 6) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length >= 4) {
      _verifyPin();
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _verifyPin() async {
    if (_isVerifying) return;
    setState(() => _isVerifying = true);

    if (FailedAttemptTracker.isLockedOut) {
      final remaining = FailedAttemptTracker.lockoutRemaining;
      setState(() {
        _error = 'Locked out. Try again in ${remaining.inSeconds}s';
        _pin = '';
        _isVerifying = false;
      });
      _shakeController.forward(from: 0);
      return;
    }

    final valid = await KeyManager.verifyPin(_pin);
    if (valid) {
      FailedAttemptTracker.reset();
      final guard = context.read<SecurityGuard>();
      guard.lock(); // Will be unlocked by onAuthSuccess path
      widget.onAuthenticated();
    } else {
      FailedAttemptTracker.recordFailure();
      _shakeController.forward(from: 0);
      setState(() {
        _error = 'Incorrect PIN';
        _pin = '';
        _isVerifying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final guard = context.watch<SecurityGuard>();

    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeController,
          child: Column(
            children: [
              const Spacer(flex: 2),
              // Logo
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6C5CE7), Color(0xFFa29bfe)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.photo_library_rounded, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text(
                'Akshu Gallery',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter your PIN to unlock',
                style: TextStyle(
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 32),

              // PIN dots
              AnimatedBuilder(
                animation: _shakeAnimation,
                builder: (context, child) {
                  final offset = _shakeAnimation.value * 10 *
                      ((_shakeController.value * 8).truncate().isOdd ? 1 : -1);
                  return Transform.translate(
                    offset: Offset(offset, 0),
                    child: child,
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(6, (i) {
                    final filled = i < _pin.length;
                    return Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? AppColors.primary
                            : (isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariantLight),
                        border: Border.all(
                          color: _error != null
                              ? AppColors.error
                              : (filled ? AppColors.primary : AppColors.dividerLight),
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ],

              const Spacer(),

              // Numpad
              _buildNumpad(isDark),

              // Biometric button
              if (guard.settings.biometricEnabled && guard.biometricsAvailable) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _tryBiometric,
                  icon: const Icon(Icons.fingerprint_rounded, size: 28),
                  label: const Text('Use Biometric'),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumpad(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: Column(
        children: [
          for (final row in [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['', '0', '⌫'],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: row.map((key) {
                  if (key.isEmpty) return const SizedBox(width: 72, height: 72);
                  return _buildKey(key, isDark);
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildKey(String key, bool isDark) {
    return InkWell(
      onTap: () {
        if (key == '⌫') {
          _onBackspace();
        } else {
          _onDigit(key);
        }
      },
      borderRadius: BorderRadius.circular(36),
      child: Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariantLight,
        ),
        child: key == '⌫'
            ? Icon(
                Icons.backspace_outlined,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
              )
            : Text(
                key,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500),
              ),
      ),
    );
  }
}
