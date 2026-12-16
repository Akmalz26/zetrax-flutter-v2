import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';

/// Kunci Aplikasi PIN 4-Digit (`PRD.md` §6.2 & §6.13 Keamanan).
class AppPinHelper {
  static const String pinStorageKey = 'zetrax_security_pin';

  static Future<String?> getSavedPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(pinStorageKey);
  }

  static Future<void> savePin(String? pin) async {
    final prefs = await SharedPreferences.getInstance();
    if (pin == null || pin.isEmpty) {
      await prefs.remove(pinStorageKey);
    } else {
      await prefs.setString(pinStorageKey, pin);
    }
  }
}

/// Interactive 4-digit PIN setup or verification modal sheet.
class PinPadSheet extends StatefulWidget {
  const PinPadSheet({
    super.key,
    required this.isSetupMode,
    this.expectedPin,
    this.onBiometricUnlock,
    this.biometricLabel,
  });

  final bool isSetupMode;
  final String? expectedPin;
  final Future<bool> Function()? onBiometricUnlock;
  final String? biometricLabel;

  @override
  State<PinPadSheet> createState() => _PinPadSheetState();
}

class _PinPadSheetState extends State<PinPadSheet> {
  String _digits = '';
  String? _error;

  void _onDigit(String d) {
    if (_digits.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _digits += d;
      _error = null;
    });

    if (_digits.length == 4) {
      if (widget.isSetupMode) {
        Navigator.of(context).pop(_digits);
      } else if (_digits == widget.expectedPin) {
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop('verified');
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _digits = '';
          _error = context.tr(
            'PIN salah, silakan coba lagi.',
            'Incorrect PIN, please try again.',
          );
        });
      }
    }
  }

  void _onBackspace() {
    if (_digits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 5,
            decoration: BoxDecoration(
              color: c.softAccent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 18),
          const ZetraxBrandLogo(size: 54, showSurfaceBadge: true),
          const SizedBox(height: 12),
          Text(
            widget.isSetupMode
                ? context.tr(
                    'Buat PIN Keamanan 4 Digit',
                    'Create 4-Digit Security PIN',
                  )
                : context.tr('Masukkan PIN Zetrax', 'Enter Zetrax PIN'),
            style: AppTypography.title3.copyWith(color: c.ink),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) {
              final filled = i < _digits.length;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: filled ? c.brand : c.surfaceSecondary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: filled ? c.brand : c.muted.withValues(alpha: 0.4),
                  ),
                ),
              );
            }),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: AppTypography.caption.copyWith(color: c.expense),
            ),
          ],
          const SizedBox(height: 22),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['', '0', '⌫'],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final key in row)
                    SizedBox(
                      width: 76,
                      height: 54,
                      child: key.isEmpty
                          ? const SizedBox.shrink()
                          : Material(
                              color: c.surfaceSecondary,
                              borderRadius: BorderRadius.circular(27),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(27),
                                onTap: key == '⌫'
                                    ? _onBackspace
                                    : () => _onDigit(key),
                                child: Center(
                                  child: key == '⌫'
                                      ? Icon(
                                          CupertinoIcons.delete_left,
                                          size: 20,
                                          color: c.ink,
                                        )
                                      : Text(
                                          key,
                                          style: AppTypography.title2.tabular
                                              .copyWith(color: c.ink),
                                        ),
                                ),
                              ),
                            ),
                    ),
                ],
              ),
            ),
          if (!widget.isSetupMode && widget.onBiometricUnlock != null) ...[
            TextButton.icon(
              onPressed: () async {
                final ok = await widget.onBiometricUnlock!();
                if (ok && context.mounted) {
                  HapticFeedback.mediumImpact();
                  Navigator.of(context).pop('verified');
                }
              },
              icon: Icon(
                CupertinoIcons.person_crop_square,
                size: 18,
                color: c.brand,
              ),
              label: Text(
                '${context.tr('Buka dengan', 'Unlock with')} ${widget.biometricLabel ?? context.tr('Biometrik', 'Biometrics')}',
                style: AppTypography.subheadline.copyWith(
                  color: c.brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (widget.isSetupMode)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                context.tr('Batal', 'Cancel'),
                style: AppTypography.subheadline.copyWith(color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}
