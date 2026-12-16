import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';

@immutable
class LoginAuditEntry {
  const LoginAuditEntry({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.osVersion,
    required this.loginMethod,
    required this.loggedInAt,
    this.isCurrentDevice = false,
  });

  final String id;
  final String deviceName;
  final String platform;
  final String osVersion;
  final String loginMethod;
  final DateTime loggedInAt;
  final bool isCurrentDevice;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'device_name': deviceName,
        'platform': platform,
        'os_version': osVersion,
        'login_method': loginMethod,
        'logged_in_at': loggedInAt.toUtc().toIso8601String(),
      };

  factory LoginAuditEntry.fromMap(
    Map<String, dynamic> map, {
    String? currentDeviceName,
  }) {
    final name = (map['device_name'] as String?) ?? 'Perangkat Tidak Dikenal';
    return LoginAuditEntry(
      id: '${map['id'] ?? DateTime.now().millisecondsSinceEpoch}',
      deviceName: name,
      platform: (map['platform'] as String?) ?? 'Mobile',
      osVersion: (map['os_version'] as String?) ?? '',
      loginMethod: (map['login_method'] as String?) ?? 'password',
      loggedInAt: DateTime.tryParse('${map['logged_in_at'] ?? ''}')?.toLocal() ??
          DateTime.now(),
      isCurrentDevice: currentDeviceName != null && name == currentDeviceName,
    );
  }
}

/// Records and retrieves device login audit trail entries across Supabase (`login_audit_logs`)
/// and local storage fallback so users can monitor every device that signed into their account.
class LoginAuditService {
  static const String _localCacheKey = 'zetrax_login_audit_cache_v1';

  Future<({String deviceName, String platform, String osVersion})>
      currentDeviceMeta() async {
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isIOS) {
        final ios = await plugin.iosInfo;
        final model = ios.name.trim().isNotEmpty ? ios.name.trim() : ios.utsname.machine;
        return (
          deviceName: model,
          platform: 'iOS',
          osVersion: '${ios.systemName} ${ios.systemVersion}',
        );
      }
      if (Platform.isAndroid) {
        final android = await plugin.androidInfo;
        return (
          deviceName: '${android.manufacturer} ${android.model}'.trim(),
          platform: 'Android',
          osVersion: 'Android ${android.version.release}',
        );
      }
      if (Platform.isMacOS) {
        final mac = await plugin.macOsInfo;
        return (
          deviceName: mac.computerName,
          platform: 'macOS',
          osVersion: mac.osRelease,
        );
      }
    } catch (_) {}
    return (
      deviceName: 'Perangkat Zetrax',
      platform: kIsWeb ? 'Web' : 'Mobile',
      osVersion: '',
    );
  }

  Future<void> recordLogin({String method = 'Email & Kata Sandi'}) async {
    final meta = await currentDeviceMeta();
    final now = DateTime.now();

    // Always cache locally
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await _readLocalCache(prefs, meta.deviceName);
      final localEntry = LoginAuditEntry(
        id: 'local_${now.millisecondsSinceEpoch}',
        deviceName: meta.deviceName,
        platform: meta.platform,
        osVersion: meta.osVersion,
        loginMethod: method,
        loggedInAt: now,
        isCurrentDevice: true,
      );
      final updated = [localEntry, ...existing].take(20).toList();
      await prefs.setString(
        _localCacheKey,
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}

    // Persist to Supabase `login_audit_logs` when signed in
    final client = SupabaseConfig.clientOrNull;
    final uid = client?.auth.currentUser?.id;
    if (client != null && uid != null) {
      try {
        await client.from('login_audit_logs').insert(<String, dynamic>{
          'user_id': uid,
          'device_name': meta.deviceName,
          'platform': meta.platform,
          'os_version': meta.osVersion,
          'login_method': method,
          'app_version': '1.0.0',
          'logged_in_at': now.toUtc().toIso8601String(),
        });
      } catch (_) {}
    }
  }

  Future<List<LoginAuditEntry>> fetchAuditTrail() async {
    final meta = await currentDeviceMeta();
    final client = SupabaseConfig.clientOrNull;
    final uid = client?.auth.currentUser?.id;

    if (client != null && uid != null) {
      try {
        final rows = await client
            .from('login_audit_logs')
            .select()
            .eq('user_id', uid)
            .order('logged_in_at', ascending: false)
            .limit(30);

        if (rows.isNotEmpty) {
          return rows
              .map(
                (r) => LoginAuditEntry.fromMap(
                  r,
                  currentDeviceName: meta.deviceName,
                ),
              )
              .toList();
        }
      } catch (_) {}
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = await _readLocalCache(prefs, meta.deviceName);
      if (cached.isNotEmpty) return cached;
    } catch (_) {}

    // Ensure current active device is always visible in the trail
    return [
      LoginAuditEntry(
        id: 'current_session',
        deviceName: meta.deviceName,
        platform: meta.platform,
        osVersion: meta.osVersion,
        loginMethod: 'Sesi Aktif Saat Ini',
        loggedInAt: DateTime.now(),
        isCurrentDevice: true,
      ),
    ];
  }

  Future<void> signOutOtherDevices() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || client.auth.currentSession == null) return;
    await client.auth.signOut(scope: SignOutScope.others);
  }

  Future<List<LoginAuditEntry>> _readLocalCache(
    SharedPreferences prefs,
    String currentDeviceName,
  ) async {
    final raw = prefs.getString(_localCacheKey);
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => LoginAuditEntry.fromMap(
            m,
            currentDeviceName: currentDeviceName,
          ),
        )
        .toList();
  }
}
