import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_l10n.dart';
import '../../shared/providers/app_providers.dart';

/// Checks whether the current user is allowed to access a gated feature.
/// In Guest mode (not logged in), only Manual & Voice transactions are allowed.
/// For all other features (especially AI Assistant), prompts the user to log in.
bool requireLoginForFeature(
  BuildContext context,
  WidgetRef ref, {
  required String featureName,
}) {
  final isGuest = ref.read(isGuestModeProvider);
  if (!isGuest) return true;

  HapticFeedback.mediumImpact();
  AdaptiveAlertDialog.show(
    context: context,
    title: context.tr('Login Diperlukan', 'Login Required'),
    message: context.tr(
      'Fitur $featureName hanya tersedia setelah masuk ke akun Zetrax. Di mode Guest, Anda hanya dapat mencoba transaksi Manual dan Suara.',
      '$featureName is only available after signing in to your Zetrax account. In Guest mode, you can only try Manual and Voice transactions.',
    ),
    icon: PlatformInfo.isIOS26OrHigher()
        ? 'lock.shield.fill'
        : Icons.lock_outline_rounded,
    actions: [
      AlertAction(
        title: context.tr('Nanti', 'Later'),
        style: AlertActionStyle.cancel,
        onPressed: () {},
      ),
      AlertAction(
        title: context.tr('Masuk / Daftar', 'Sign In / Sign Up'),
        style: AlertActionStyle.primary,
        onPressed: () {
          if (context.mounted) {
            context.push('/login');
          }
        },
      ),
    ],
  );
  return false;
}
