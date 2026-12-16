import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';

/// Gateway contract for the 6-digit OTP password reset flow.
/// Abstracted so unit & widget tests can verify every branch deterministically.
abstract class PasswordResetGateway {
  Future<bool> isEmailRegistered(String email);
  Future<void> sendRecoveryOtp(String email);
  Future<void> verifyRecoveryOtp({required String email, required String otp});
  Future<void> updatePassword(String newPassword);
}

class SupabasePasswordResetGateway implements PasswordResetGateway {
  SupabasePasswordResetGateway({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  @override
  Future<bool> isEmailRegistered(String email) async {
    final normalized = email.trim().toLowerCase();
    final resp = await _http
        .post(
          Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
          headers: <String, String>{
            'Content-Type': 'application/json',
            'apikey': SupabaseConfig.publishableKey,
          },
          body: jsonEncode(<String, dynamic>{
            'mode': 'check_email_registered',
            'email': normalized,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Gagal memeriksa email.');
    }
    return decoded['registered'] == true;
  }

  @override
  Future<void> sendRecoveryOtp(String email) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      throw Exception('Layanan cloud belum siap. Periksa koneksi internet.');
    }
    await client.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  @override
  Future<void> verifyRecoveryOtp({
    required String email,
    required String otp,
  }) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      throw Exception('Layanan cloud belum siap. Periksa koneksi internet.');
    }
    await client.auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: otp.trim(),
      type: OtpType.recovery,
    );
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      throw Exception('Layanan cloud belum siap. Periksa koneksi internet.');
    }
    await client.auth.updateUser(UserAttributes(password: newPassword));
    // End recovery session cleanly so user logs in freshly with their new password.
    await client.auth.signOut();
  }
}

/// Manages progressive, exponentially increasing OTP resend cooldowns per email.
/// Attempt 1 -> 30s, Attempt 2 -> 60s, Attempt 3 -> 120s, Attempt 4 -> 240s, Attempt 5+ -> 300s.
class OtpResendCooldownManager {
  OtpResendCooldownManager({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const int baseSeconds = 30;
  static const int maxSeconds = 300;
  static const Duration _inactivityReset = Duration(hours: 1);

  static int cooldownSecondsForAttempt(int attemptCount) {
    if (attemptCount <= 1) return baseSeconds;
    final exp = math.min(attemptCount - 1, 5);
    return math.min(baseSeconds * (1 << exp), maxSeconds);
  }

  String _attemptsKey(String email) =>
      'zetrax_otp_attempts_${email.trim().toLowerCase()}';
  String _untilKey(String email) =>
      'zetrax_otp_until_${email.trim().toLowerCase()}';
  String _lastSentKey(String email) =>
      'zetrax_otp_last_${email.trim().toLowerCase()}';

  Future<({int attempts, int remainingSeconds})> readState(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_lastSentKey(email));
      final nowMs = _clock().millisecondsSinceEpoch;
      if (lastMs != null &&
          nowMs - lastMs > _inactivityReset.inMilliseconds) {
        await clear(email);
        return (attempts: 0, remainingSeconds: 0);
      }

      final attempts = prefs.getInt(_attemptsKey(email)) ?? 0;
      final untilMs = prefs.getInt(_untilKey(email)) ?? 0;
      final diffSec = ((untilMs - nowMs) / 1000).ceil();
      return (
        attempts: attempts,
        remainingSeconds: diffSec > 0 ? diffSec : 0,
      );
    } catch (_) {
      return (attempts: 0, remainingSeconds: 0);
    }
  }

  Future<({int attempts, int cooldownSeconds})> recordSend(String email) async {
    final current = await readState(email);
    final nextAttempt = current.attempts + 1;
    final seconds = cooldownSecondsForAttempt(nextAttempt);
    final nowMs = _clock().millisecondsSinceEpoch;
    final untilMs = nowMs + (seconds * 1000);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_attemptsKey(email), nextAttempt);
      await prefs.setInt(_untilKey(email), untilMs);
      await prefs.setInt(_lastSentKey(email), nowMs);
    } catch (_) {}

    return (attempts: nextAttempt, cooldownSeconds: seconds);
  }

  Future<void> clear(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_attemptsKey(email));
      await prefs.remove(_untilKey(email));
      await prefs.remove(_lastSentKey(email));
    } catch (_) {}
  }

  static String formatCountdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = (safe ~/ 60).toString().padLeft(2, '0');
    final seconds = (safe % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
