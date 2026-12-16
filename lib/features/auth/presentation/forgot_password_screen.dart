import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/remote/password_reset_gateway.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';
import '../../../shared/widgets/zetrax_toast.dart';

enum _ResetStep { email, otp, newPassword }

/// 3-Step 6-Digit OTP Password Reset Screen:
/// 1. Email input -> checks if email is registered; blocks & notifies "Email tidak terdaftar" if not.
/// 2. 6-digit OTP verification -> progressive escalating resend cooldown timer & "OTP salah" alert.
/// 3. New Password + Confirm New Password -> updates password securely.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialEmail = '',
  });

  final String initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  _ResetStep _step = _ResetStep.email;

  late final TextEditingController _emailCtrl = TextEditingController(
    text: widget.initialEmail,
  );
  final TextEditingController _otpCtrl = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  String? _errorMessage;

  Timer? _countdownTimer;
  int _resendRemainingSec = 0;
  int _resendAttemptCount = 0;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _otpFocusNode.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() => _resendRemainingSec = seconds);
    if (seconds <= 0) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendRemainingSec <= 1) {
        timer.cancel();
        setState(() => _resendRemainingSec = 0);
      } else {
        setState(() => _resendRemainingSec -= 1);
      }
    });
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

  Future<void> _submitEmail() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim().toLowerCase();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = 'Masukkan alamat email yang valid.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final gateway = ref.read(passwordResetGatewayProvider);
      final cooldown = ref.read(otpResendCooldownProvider);

      final isRegistered = await gateway.isEmailRegistered(email);
      if (!mounted) return;

      if (!isRegistered) {
        HapticFeedback.heavyImpact();
        setState(() => _errorMessage = 'Email tidak terdaftar');
        ZetraxToast.show(
          context,
          message: 'Email tidak terdaftar',
          type: ZetraxToastType.error,
        );
        return;
      }

      // Check existing cooldown before triggering another OTP email
      final existing = await cooldown.readState(email);
      if (!mounted) return;
      if (existing.remainingSeconds > 0) {
        setState(() {
          _resendAttemptCount = existing.attempts;
          _step = _ResetStep.otp;
          _errorMessage = null;
        });
        _startCountdown(existing.remainingSeconds);
        ZetraxToast.show(
          context,
          message:
              'Kode OTP sebelumnya masih berlaku. Tunggu jeda sebelum mengirim ulang.',
          type: ZetraxToastType.info,
        );
        return;
      }

      await gateway.sendRecoveryOtp(email);
      final recorded = await cooldown.recordSend(email);
      if (!mounted) return;

      HapticFeedback.mediumImpact();
      setState(() {
        _resendAttemptCount = recorded.attempts;
        _otpCtrl.clear();
        _step = _ResetStep.otp;
        _errorMessage = null;
      });
      _startCountdown(recorded.cooldownSeconds);
      ZetraxToast.show(
        context,
        message: 'Kode OTP 6 digit telah dikirim ke $email',
        type: ZetraxToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = _friendlyError(e, fallback: 'Gagal mengirim kode OTP.');
      setState(() => _errorMessage = msg);
      ZetraxToast.show(
        context,
        message: msg,
        type: ZetraxToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resendOtp() async {
    if (_resendRemainingSec > 0 || _isLoading) return;
    final email = _emailCtrl.text.trim().toLowerCase();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final gateway = ref.read(passwordResetGatewayProvider);
      final cooldown = ref.read(otpResendCooldownProvider);

      await gateway.sendRecoveryOtp(email);
      final recorded = await cooldown.recordSend(email);
      if (!mounted) return;

      HapticFeedback.selectionClick();
      setState(() {
        _resendAttemptCount = recorded.attempts;
        _otpCtrl.clear();
      });
      _startCountdown(recorded.cooldownSeconds);
      ZetraxToast.show(
        context,
        message:
            'Kode OTP baru telah dikirim. Jeda berikutnya ${OtpResendCooldownManager.formatCountdown(recorded.cooldownSeconds)}.',
        type: ZetraxToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = _friendlyError(e, fallback: 'Gagal mengirim ulang kode OTP.');
      setState(() => _errorMessage = msg);
      ZetraxToast.show(
        context,
        message: msg,
        type: ZetraxToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();
    final email = _emailCtrl.text.trim().toLowerCase();
    final otp = _otpCtrl.text.trim();

    if (otp.length != 6) {
      setState(() => _errorMessage = 'Masukkan 6 digit kode OTP.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final gateway = ref.read(passwordResetGatewayProvider);
      final cooldown = ref.read(otpResendCooldownProvider);

      await gateway.verifyRecoveryOtp(email: email, otp: otp);
      await cooldown.clear(email);
      _countdownTimer?.cancel();
      if (!mounted) return;

      HapticFeedback.mediumImpact();
      setState(() {
        _step = _ResetStep.newPassword;
        _errorMessage = null;
      });
      ZetraxToast.show(
        context,
        message: 'OTP terverifikasi! Silakan masukkan kata sandi baru.',
        type: ZetraxToastType.success,
      );
    } catch (_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _errorMessage = 'OTP salah');
      ZetraxToast.show(
        context,
        message: 'OTP salah',
        type: ZetraxToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitNewPassword() async {
    FocusScope.of(context).unfocus();
    final pwd = _newPasswordCtrl.text;
    final confirm = _confirmPasswordCtrl.text;

    if (pwd.length < 8) {
      setState(
        () => _errorMessage = 'Kata sandi baru minimal terdiri dari 8 karakter.',
      );
      return;
    }
    if (pwd != confirm) {
      setState(
        () => _errorMessage = 'Konfirmasi kata sandi baru tidak cocok.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final gateway = ref.read(passwordResetGatewayProvider);
      await gateway.updatePassword(pwd);
      ref.invalidate(authSessionProvider);
      if (!mounted) return;

      HapticFeedback.mediumImpact();
      ZetraxToast.show(
        context,
        message: 'Kata sandi berhasil diperbarui! Silakan masuk kembali.',
        type: ZetraxToastType.success,
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/login');
      }
    } catch (e) {
      if (!mounted) return;
      final msg =
          _friendlyError(e, fallback: 'Gagal menyimpan kata sandi baru.');
      setState(() => _errorMessage = msg);
      ZetraxToast.show(
        context,
        message: msg,
        type: ZetraxToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _friendlyError(Object err, {required String fallback}) {
    final raw = err.toString().toLowerCase();
    if (raw.contains('rate limit') || raw.contains('over_email_send_rate_limit')) {
      return 'Terlalu banyak permintaan email. Silakan tunggu beberapa saat.';
    }
    if (raw.contains('network') || raw.contains('socketexception')) {
      return 'Koneksi internet tidak tersedia. Coba lagi nanti.';
    }
    final cleaned = err.toString().replaceFirst('Exception: ', '').trim();
    return cleaned.isNotEmpty ? cleaned : fallback;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Reset Kata Sandi', 'Reset Password'),
        useNativeToolbar: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            topPad,
            AppSpacing.screenPadding,
            32,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: ZetraxBrandLogo(size: 68, showSurfaceBadge: true),
                ),
                const SizedBox(height: 16),
                _StepIndicator(currentStep: _step),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: switch (_step) {
                    _ResetStep.email => _buildEmailCard(c),
                    _ResetStep.otp => _buildOtpCard(c),
                    _ResetStep.newPassword => _buildNewPasswordCard(c),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailCard(ZetraxColors c) {
    return Container(
      key: const ValueKey('reset_step_email'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Masukkan Email Akun', 'Enter Account Email'),
            style: AppTypography.title2.copyWith(color: c.ink),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Kami akan memeriksa email terdaftar Anda dan mengirimkan kode OTP 6 digit untuk verifikasi.',
              'We will verify your registered email and send a 6-digit OTP code.',
            ),
            style: AppTypography.footnote.copyWith(color: c.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          _ResetField(
            controller: _emailCtrl,
            label: context.tr('Email terdaftar', 'Registered email'),
            placeholder: context.tr('nama@email.com', 'name@email.com'),
            icon: CupertinoIcons.mail,
            keyboardType: TextInputType.emailAddress,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _ErrorBanner(message: _errorMessage!),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: AdaptiveButton(
              onPressed: _isLoading ? null : _submitEmail,
              label: _isLoading
                  ? context.tr('Memeriksa email...', 'Checking email...')
                  : context.tr('Kirim Kode OTP', 'Send OTP Code'),
              color: c.brand,
              textColor: Colors.white,
              borderRadius: BorderRadius.circular(25),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpCard(ZetraxColors c) {
    final otpText = _otpCtrl.text;
    final canResend = _resendRemainingSec == 0 && !_isLoading;

    return Container(
      key: const ValueKey('reset_step_otp'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Verifikasi OTP 6 Digit', 'Verify 6-Digit OTP'),
            style: AppTypography.title2.copyWith(color: c.ink),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Masukkan kode OTP 6 digit yang telah dikirim ke ${_emailCtrl.text.trim().toLowerCase()}.',
              'Enter the 6-digit OTP code sent to ${_emailCtrl.text.trim().toLowerCase()}.',
            ),
            style: AppTypography.footnote.copyWith(color: c.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          // 6 visual digit boxes backed by a clean numeric TextField
          GestureDetector(
            onTap: () => _otpFocusNode.requestFocus(),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(6, (index) {
                    final hasChar = index < otpText.length;
                    final char = hasChar ? otpText[index] : '';
                    final isCurrent = index == otpText.length &&
                        _otpFocusNode.hasFocus;
                    return Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: 54,
                        margin: EdgeInsets.only(right: index < 5 ? 8 : 0),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.surfaceSecondary,
                          borderRadius: AppSpacing.brCompact,
                          border: Border.all(
                            color: isCurrent || hasChar
                                ? c.brand
                                : c.divider,
                            width: isCurrent || hasChar ? 1.8 : 1.0,
                          ),
                        ),
                        child: Text(
                          char,
                          style: AppTypography.title2.tabular.copyWith(
                            color: c.ink,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                Opacity(
                  opacity: 0.01,
                  child: TextField(
                    key: const ValueKey('otp_input_field'),
                    controller: _otpCtrl,
                    focusNode: _otpFocusNode,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                    ),
                    onChanged: (_) => setState(() {
                      if (_errorMessage != null) _errorMessage = null;
                    }),
                    onSubmitted: (_) => _verifyOtp(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  _resendRemainingSec > 0
                      ? 'Kirim ulang dalam ${OtpResendCooldownManager.formatCountdown(_resendRemainingSec)}'
                      : 'Belum menerima kode OTP?',
                  style: AppTypography.footnote.tabular.copyWith(
                    color: c.muted,
                  ),
                ),
              ),
              TextButton(
                onPressed: canResend ? _resendOtp : null,
                child: Text(
                  'Kirim ulang',
                  style: AppTypography.footnoteEmphasized.copyWith(
                    color: canResend ? c.brand : c.muted.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
          if (_resendAttemptCount >= 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Percobaan kirim ulang ke-$_resendAttemptCount — jeda waktu meningkat otomatis demi keamanan.',
                style: AppTypography.caption.copyWith(color: c.muted),
              ),
            ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            _ErrorBanner(message: _errorMessage!),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: AdaptiveButton(
              onPressed: _isLoading ? null : _verifyOtp,
              label: _isLoading
                  ? context.tr('Memverifikasi...', 'Verifying...')
                  : context.tr('Verifikasi OTP', 'Verify OTP'),
              color: c.brand,
              textColor: Colors.white,
              borderRadius: BorderRadius.circular(25),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _countdownTimer?.cancel();
                      setState(() {
                        _step = _ResetStep.email;
                        _errorMessage = null;
                      });
                    },
              child: Text(
                'Ganti alamat email',
                style: AppTypography.footnote.copyWith(color: c.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewPasswordCard(ZetraxColors c) {
    final strength = _passwordStrengthScore(_newPasswordCtrl.text);
    final strengthLabel = switch (strength) {
      0 => '',
      1 => 'Lemah',
      2 => 'Cukup',
      3 => 'Kuat',
      _ => 'Sangat kuat',
    };
    final strengthColor = switch (strength) {
      1 => c.expense,
      2 => c.warning,
      _ => c.income,
    };

    return Container(
      key: const ValueKey('reset_step_new_password'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Masukkan Kata Sandi Baru', 'Enter New Password'),
            style: AppTypography.title2.copyWith(color: c.ink),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Buat kata sandi baru minimal 8 karakter yang aman dan mudah Anda ingat.',
              'Create a new password with at least 8 characters.',
            ),
            style: AppTypography.footnote.copyWith(color: c.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          _ResetField(
            controller: _newPasswordCtrl,
            label: context.tr('Kata sandi baru', 'New password'),
            placeholder: context.tr('Minimal 8 karakter', 'Minimum 8 characters'),
            icon: CupertinoIcons.lock,
            obscureText: _obscureNew,
            onChanged: (_) => setState(() {}),
            trailing: IconButton(
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
              icon: Icon(
                _obscureNew ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                size: 18,
                color: c.muted,
              ),
            ),
          ),
          if (_newPasswordCtrl.text.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 1; i <= 4; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 4 ? 5 : 0),
                      decoration: BoxDecoration(
                        color: i <= strength ? strengthColor : c.softAccent,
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
          const SizedBox(height: 14),
          _ResetField(
            controller: _confirmPasswordCtrl,
            label: context.tr(
              'Konfirmasi kata sandi baru',
              'Confirm new password',
            ),
            placeholder: context.tr(
              'Ulangi kata sandi baru',
              'Re-enter new password',
            ),
            icon: CupertinoIcons.lock_shield,
            obscureText: _obscureConfirm,
            trailing: IconButton(
              onPressed: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
              icon: Icon(
                _obscureConfirm
                    ? CupertinoIcons.eye
                    : CupertinoIcons.eye_slash,
                size: 18,
                color: c.muted,
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _ErrorBanner(message: _errorMessage!),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: AdaptiveButton(
              onPressed: _isLoading ? null : _submitNewPassword,
              label: _isLoading
                  ? context.tr('Menyimpan...', 'Saving...')
                  : context.tr('Simpan Kata Sandi Baru', 'Save New Password'),
              color: c.brand,
              textColor: Colors.white,
              borderRadius: BorderRadius.circular(25),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.currentStep});

  final _ResetStep currentStep;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final idx = currentStep.index;
    final labels = [
      'Email',
      context.tr('OTP 6 Digit', '6-Digit OTP'),
      context.tr('Sandi Baru', 'New Password'),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  height: 2,
                  color: i <= idx ? c.brand : c.divider,
                ),
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i <= idx ? c.brand : c.surfaceSecondary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${i + 1}',
                  style: AppTypography.caption.copyWith(
                    color: i <= idx ? Colors.white : c.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                labels[i],
                style: AppTypography.caption.copyWith(
                  color: i <= idx ? c.ink : c.muted,
                  fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.expense.withValues(alpha: 0.12),
        borderRadius: AppSpacing.brCompact,
      ),
      child: Row(
        children: [
          Icon(
            CupertinoIcons.exclamationmark_circle,
            size: 18,
            color: c.expense,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.footnote.copyWith(color: c.expense),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResetField extends StatelessWidget {
  const _ResetField({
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
