import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class BiometricCapability {
  const BiometricCapability({
    required this.isSupported,
    required this.hasFaceId,
    required this.hasFingerprint,
    required this.label,
  });

  final bool isSupported;
  final bool hasFaceId;
  final bool hasFingerprint;
  final String label;

  static const BiometricCapability unavailable = BiometricCapability(
    isSupported: false,
    hasFaceId: false,
    hasFingerprint: false,
    label: 'Biometrik tidak tersedia',
  );
}

/// Hardware biometric authentication service (Face ID / Touch ID / Fingerprint)
/// backed by `local_auth`. Abstracted for clean testing.
class BiometricAuthService {
  BiometricAuthService({LocalAuthentication? localAuth})
      : _auth = localAuth ?? LocalAuthentication();

  static const String prefBiometricEnabled = 'zetrax_security_biometric_enabled';

  final LocalAuthentication _auth;

  Future<BiometricCapability> checkCapability() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) {
        return BiometricCapability.unavailable;
      }

      final types = await _auth.getAvailableBiometrics();
      final hasFace = types.contains(BiometricType.face);
      final hasFinger = types.contains(BiometricType.fingerprint) ||
          types.contains(BiometricType.strong) ||
          types.contains(BiometricType.weak);

      if (!hasFace && !hasFinger) {
        return BiometricCapability.unavailable;
      }

      final label = hasFace && hasFinger
          ? 'Face ID / Sidik Jari'
          : (hasFace ? 'Face ID' : 'Sidik Jari / Touch ID');

      return BiometricCapability(
        isSupported: true,
        hasFaceId: hasFace,
        hasFingerprint: hasFinger,
        label: label,
      );
    } catch (_) {
      return BiometricCapability.unavailable;
    }
  }

  Future<bool> authenticate({
    String reason = 'Verifikasi identitas untuk membuka kunci Zetrax',
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefBiometricEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefBiometricEnabled, enabled);
    } catch (_) {}
  }
}
