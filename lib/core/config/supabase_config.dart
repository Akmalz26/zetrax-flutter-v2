import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized Supabase connection configuration for Zetrax (`wfpuauuqsrrfnjctbxyw`).
/// Uses the public publishable key only; server secrets (`GEMINI_API_KEY`, `service_role`)
/// never reside in client code (`PRD.md` §4 & §9).
abstract final class SupabaseConfig {
  static const String projectId = 'wfpuauuqsrrfnjctbxyw';
  static const String url = 'https://wfpuauuqsrrfnjctbxyw.supabase.co';
  static const String publishableKey =
      'sb_publishable_g3I4QefADfVwjwqZ9hbDfw_BEuw4F-D';
  static const String aiEdgeFunctionUrl = '$url/functions/v1/zetrax-ai';

  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;

  static Future<void> ensureInitialized() async {
    if (_isInitialized) return;
    await Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
    );
    _isInitialized = true;
  }

  /// Returns [SupabaseClient] when initialized, or `null` in isolated unit/widget tests.
  static SupabaseClient? get clientOrNull {
    if (!_isInitialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static User? get currentUser => clientOrNull?.auth.currentUser;
  static Session? get currentSession => clientOrNull?.auth.currentSession;
}
