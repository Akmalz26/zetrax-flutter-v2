import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/supabase_config.dart';
import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';
import 'splash_screen.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Supabase Authentication Screen (`PRD.md` §6.2):
/// Supports Login, Register (min 8 chars + password strength indicator + Terms consent),
/// Forgot Password reset email, friendly error messages, and Offline-First continuation.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.initialRegister = false,
  });

  final bool initialRegister;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late bool _isRegister = widget.initialRegister;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  int _passwordStrengthScore(String pwd) {
    if (pwd.isEmpty) return 0;
    var score = 0;
    if (pwd.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(pwd) && RegExp(r'[a-z]').hasMatch(pwd)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(pwd)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(pwd) || pwd.length >= 12) score++;
    return score.clamp(1, 4);
  }

  String _friendlyAuthError(Object error) {
    final raw = error.toString().toLowerCase();
    if (raw.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah. Silakan periksa kembali.';
    }
    if (raw.contains('user already registered') ||
        raw.contains('already been registered')) {
      return 'Email ini sudah terdaftar. Silakan masuk ke akun Anda.';
    }
    if (raw.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Silakan cek kotak masuk email Anda.';
    }
    if (raw.contains('rate limit') || raw.contains('over_email_send_rate_limit')) {
      return 'Terlalu banyak percobaan dalam waktu singkat. Coba lagi sebentar.';
    }
    if (raw.contains('network') || raw.contains('socketexception')) {
      return 'Tidak ada koneksi internet. Kamu tetap bisa masuk ke Mode Offline.';
    }
    if (error is AuthException) {
      return error.message;
    }
    return 'Gagal memproses autentikasi. Silakan coba kembali.';
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final name = _nameCtrl.text.trim();

    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = 'Masukkan alamat email yang valid.');
      return;
    }
    if (password.length < 8) {
      setState(
        () => _errorMessage = 'Kata sandi minimal terdiri dari 8 karakter.',
      );
      return;
    }
    if (_isRegister && name.isEmpty) {
      setState(() => _errorMessage = 'Masukkan nama lengkap Anda.');
      return;
    }
    if (_isRegister && password != _confirmPasswordCtrl.text) {
      setState(
        () => _errorMessage = 'Konfirmasi kata sandi tidak cocok.',
      );
      return;
    }
    if (_isRegister && !_acceptedTerms) {
      setState(
        () => _errorMessage = 'Setujui Syarat Layanan & Kebijakan Privasi.',
      );
      return;
    }

    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      setState(() => _errorMessage = 'Layanan cloud belum diinisialisasi.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isRegister) {
        final res = await client.auth.signUp(
          email: email,
          password: password,
          data: {'display_name': name},
        );
        await ref
            .read(financeRepositoryProvider)
            .updateUserPreferences(displayName: name);

        if (res.session != null) {
          await _markSignedInAndSync(loginMethod: 'Pendaftaran Akun');
          if (mounted) {
            ZetraxToast.show(
              context,
              message: 'Akun berhasil dibuat & disinkronkan!',
              type: ZetraxToastType.success,
            );
            context.go('/home');
          }
        } else {
          setState(() => _isRegister = false);
          if (mounted) {
            AdaptiveAlertDialog.show(
              context: context,
              title: 'Verifikasi Email Dikirim',
              message:
                  'Kami telah mengirimkan tautan verifikasi ke $email. Silakan konfirmasi lalu masuk.',
              actions: [
                AlertAction(
                  title: 'Mengerti',
                  style: AlertActionStyle.primary,
                  onPressed: () {},
                ),
              ],
            );
          }
        }
      } else {
        await client.auth.signInWithPassword(
          email: email,
          password: password,
        );
        await _markSignedInAndSync(loginMethod: 'Email & Kata Sandi');
        if (mounted) {
          ZetraxToast.show(
            context,
            message: 'Selamat datang kembali!',
            type: ZetraxToastType.success,
          );
          context.go('/home');
        }
      }
    } catch (e) {
      setState(() => _errorMessage = _friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markSignedInAndSync({
    String loginMethod = 'Email & Kata Sandi',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(SplashScreen.prefOnboardingDone, true);
      await prefs.setBool(SplashScreen.prefOfflineGuestMode, false);
    } catch (_) {}
    ref.invalidate(authSessionProvider);
    await ref.read(loginAuditServiceProvider).recordLogin(method: loginMethod);
    await ref
        .read(supabaseSyncServiceProvider)
        .syncOnLoginOrRefresh(preferCloudOnLogin: true);
  }

  void _handleForgotPassword() {
    HapticFeedback.selectionClick();
    final typedEmail = _emailCtrl.text.trim();
    final encoded = Uri.encodeQueryComponent(typedEmail);
    context.push(
      typedEmail.isNotEmpty
          ? '/forgot-password?email=$encoded'
          : '/forgot-password',
    );
  }

  Future<void> _continueOffline() async {
    HapticFeedback.selectionClick();
    try {
      await ref.read(financeRepositoryProvider).clearAllForGuest();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(SplashScreen.prefOnboardingDone, true);
      await prefs.setBool(SplashScreen.prefOfflineGuestMode, true);
    } catch (_) {}
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final strength = _passwordStrengthScore(_passwordCtrl.text);
    final strengthLabel = switch (strength) {
      0 => '',
      1 => context.tr('Lemah', 'Weak'),
      2 => context.tr('Cukup', 'Fair'),
      3 => context.tr('Kuat', 'Strong'),
      _ => context.tr('Sangat kuat', 'Very strong'),
    };
    final strengthColor = switch (strength) {
      1 => c.expense,
      2 => c.warning,
      _ => c.income,
    };

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenPadding,
              vertical: 20,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: ZetraxBrandLogo(size: 84, showSurfaceBadge: true),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isRegister
                        ? context.tr('Buat Akun Zetrax', 'Create Zetrax Account')
                        : context.tr(
                            'Selamat Datang di Zetrax',
                            'Welcome to Zetrax',
                          ),
                    textAlign: TextAlign.center,
                    style: AppTypography.title1.copyWith(color: c.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'Sinkronkan dompet, transaksi & asisten AI secara aman di semua perangkat.',
                      'Sync your wallets, transactions & AI assistant securely across devices.',
                    ),
                    textAlign: TextAlign.center,
                    style: AppTypography.footnote.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 22),
                  AdaptiveSegmentedControl(
                    labels: [
                      context.tr('Masuk', 'Sign In'),
                      context.tr('Daftar', 'Sign Up'),
                    ],
                    selectedIndex: _isRegister ? 1 : 0,
                    onValueChanged: (idx) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _isRegister = idx == 1;
                        _errorMessage = null;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppSpacing.brCard,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isRegister) ...[
                          _AuthField(
                            controller: _nameCtrl,
                            label: context.tr('Nama Lengkap', 'Full Name'),
                            placeholder: context.tr(
                              'Contoh: Raka Pratama',
                              'e.g. Alex Carter',
                            ),
                            icon: CupertinoIcons.person,
                          ),
                          const SizedBox(height: 14),
                        ],
                        _AuthField(
                          controller: _emailCtrl,
                          label: 'Email',
                          placeholder: context.tr(
                            'nama@email.com',
                            'name@email.com',
                          ),
                          icon: CupertinoIcons.mail,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 14),
                        _AuthField(
                          controller: _passwordCtrl,
                          label: context.tr('Kata sandi', 'Password'),
                          placeholder: context.tr(
                            'Minimal 8 karakter',
                            'Minimum 8 characters',
                          ),
                          icon: CupertinoIcons.lock,
                          obscureText: _obscurePassword,
                          onChanged: (_) {
                            if (_isRegister) setState(() {});
                          },
                          trailing: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? CupertinoIcons.eye
                                  : CupertinoIcons.eye_slash,
                              size: 18,
                              color: c.muted,
                            ),
                          ),
                        ),
                        if (_isRegister && _passwordCtrl.text.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (var i = 1; i <= 4; i++)
                                Expanded(
                                  child: Container(
                                    height: 4,
                                    margin: EdgeInsets.only(right: i < 4 ? 5 : 0),
                                    decoration: BoxDecoration(
                                      color: i <= strength
                                          ? strengthColor
                                          : c.softAccent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 10),
                              Text(
                                strengthLabel,
                                style: AppTypography.caption.copyWith(
                                  color: strengthColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (!_isRegister) ...[
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _handleForgotPassword,
                              child: Text(
                                context.tr(
                                  'Lupa kata sandi?',
                                  'Forgot password?',
                                ),
                                style: AppTypography.footnote.copyWith(
                                  color: c.brand,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 14),
                          _AuthField(
                            controller: _confirmPasswordCtrl,
                            label: context.tr(
                              'Konfirmasi kata sandi',
                              'Confirm password',
                            ),
                            placeholder: context.tr(
                              'Ulangi kata sandi Anda',
                              'Re-enter your password',
                            ),
                            icon: CupertinoIcons.lock_shield,
                            obscureText: _obscureConfirmPassword,
                            trailing: IconButton(
                              onPressed: () => setState(
                                () => _obscureConfirmPassword =
                                    !_obscureConfirmPassword,
                              ),
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? CupertinoIcons.eye
                                    : CupertinoIcons.eye_slash,
                                size: 18,
                                color: c.muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            borderRadius: AppSpacing.brCompact,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _acceptedTerms = !_acceptedTerms);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _acceptedTerms,
                                      activeColor: c.brand,
                                      checkColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      side: BorderSide(
                                        color: c.muted,
                                        width: 1.5,
                                      ),
                                      onChanged: (v) {
                                        HapticFeedback.selectionClick();
                                        setState(
                                          () => _acceptedTerms = v ?? false,
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'Saya menyetujui Syarat Layanan & Kebijakan Privasi (UU PDP).',
                                        'I agree to the Terms of Service & Privacy Policy.',
                                      ),
                                      style: AppTypography.caption.copyWith(
                                        color: c.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: c.expense.withValues(alpha: 0.12),
                              borderRadius: AppSpacing.brCompact,
                            ),
                            child: Text(
                              _errorMessage!,
                              style: AppTypography.footnote.copyWith(
                                color: c.expense,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 50,
                          child: AdaptiveButton(
                            onPressed: _isLoading ? null : _submit,
                            label: _isLoading
                                ? context.tr('Memproses...', 'Processing...')
                                : (_isRegister
                                    ? context.tr('Buat Akun', 'Create Account')
                                    : context.tr('Masuk', 'Sign In')),
                            color: c.brand,
                            textColor: Colors.white,
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: _continueOffline,
                      child: Text(
                        context.tr(
                          'Coba Aplikasi Tanpa Akun (Mode Guest)',
                          'Try App Without Account (Guest Mode)',
                        ),
                        style: AppTypography.subheadline.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.placeholder,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.trailing,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String placeholder;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: c.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: c.surfaceSecondary,
            borderRadius: AppSpacing.brCompact,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscureText,
                  keyboardType: keyboardType,
                  onChanged: onChanged,
                  style: AppTypography.body.copyWith(color: c.ink),
                  decoration: InputDecoration(
                    hintText: placeholder,
                    hintStyle: AppTypography.body.copyWith(color: c.muted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ],
    );
  }
}
