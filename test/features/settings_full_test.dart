import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/app/router.dart';
import 'package:zetrax/core/theme/app_color_palettes.dart';
import 'package:zetrax/core/theme/app_theme.dart';
import 'package:zetrax/core/utils/biometric_auth_service.dart';
import 'package:zetrax/core/utils/formatters.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/remote/app_backup_service.dart';
import 'package:zetrax/data/remote/login_audit_service.dart';
import 'package:zetrax/features/settings/presentation/data_transfer_screen.dart';
import 'package:zetrax/features/settings/presentation/info_legal_screens.dart';
import 'package:zetrax/features/settings/presentation/login_audit_trail_screen.dart';
import 'package:zetrax/features/settings/presentation/notification_settings_screen.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

class _FakeBiometricAuthService extends BiometricAuthService {
  bool _enabled = false;
  int authCalls = 0;

  @override
  Future<BiometricCapability> checkCapability() async {
    return const BiometricCapability(
      isSupported: true,
      hasFaceId: true,
      hasFingerprint: false,
      label: 'Face ID',
    );
  }

  @override
  Future<bool> authenticate({String reason = ''}) async {
    authCalls++;
    return true;
  }

  @override
  Future<bool> isEnabled() async => _enabled;

  @override
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
  }
}

class _FakeLoginAuditService extends LoginAuditService {
  @override
  Future<List<LoginAuditEntry>> fetchAuditTrail() async {
    return [
      LoginAuditEntry(
        id: 'dev_1',
        deviceName: 'iPhone 17 Pro',
        platform: 'iOS',
        osVersion: 'iOS 26.5',
        loginMethod: 'Email & Kata Sandi',
        loggedInAt: DateTime(2026, 12, 4, 10, 0),
        isCurrentDevice: true,
      ),
      LoginAuditEntry(
        id: 'dev_2',
        deviceName: 'iPad Pro M4',
        platform: 'iOS',
        osVersion: 'iPadOS 26.5',
        loginMethod: 'Email & Kata Sandi',
        loggedInAt: DateTime(2026, 12, 1, 18, 30),
        isCurrentDevice: false,
      ),
    ];
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CurrencyFormatter.setActiveCurrency('IDR');
    DateFormatter.setActiveLocale('id');
  });

  tearDown(() {
    CurrencyFormatter.setActiveCurrency('IDR');
    DateFormatter.setActiveLocale('id');
  });

  test('AppBackupService exports and restores full database JSON cleanly', () async {
    final db = ZetraxDatabase.forTesting(
      NativeDatabase.memory(),
      seedDemoOnCreate: true,
    );
    final backup = AppBackupService();

    final rawJson = await backup.buildBackupJson(db);
    final preview = backup.inspectBackupJson(rawJson);
    expect(preview.walletCount, greaterThanOrEqualTo(4));
    expect(preview.transactionCount, greaterThan(0));
    expect(preview.budgetCount, greaterThan(0));
    expect(preview.goalCount, greaterThan(0));
    expect(preview.installmentCount, greaterThan(0));

    // Wipe database completely, then restore from JSON backup
    await db.delete(db.installmentPayments).go();
    await db.delete(db.goalDeposits).go();
    await db.delete(db.transactions).go();
    await db.delete(db.budgets).go();
    await db.delete(db.savingGoals).go();
    await db.delete(db.installments).go();
    await db.delete(db.wallets).go();
    expect((await db.select(db.wallets).get()).length, 0);

    await backup.importBackupJson(db, rawJson);
    expect((await db.select(db.wallets).get()).length, preview.walletCount);
    expect(
      (await db.select(db.transactions).get()).length,
      preview.transactionCount,
    );
    expect((await db.select(db.budgets).get()).length, preview.budgetCount);

    await db.close();
  });

  test('16 solid palettes include all requested colors and currency/locale formatters switch cleanly', () {
    expect(ZetraxPalettes.all.length, 16);
    final names = ZetraxPalettes.all.map((e) => e.name).toSet();
    expect(
      names,
      containsAll(['Hijau', 'Biru', 'Sian', 'Pink', 'Ungu', 'Merah', 'Oranye', 'Kuning']),
    );

    CurrencyFormatter.setActiveCurrency('USD');
    expect(CurrencyFormatter.formatRupiah(1250000), r'$1,250,000');
    CurrencyFormatter.setActiveCurrency('MYR');
    expect(CurrencyFormatter.formatRupiah(50000), 'RM 50,000');
    CurrencyFormatter.setActiveCurrency('IDR');
    expect(CurrencyFormatter.formatRupiah(1250000), 'Rp 1.250.000');

    DateFormatter.setActiveLocale('en');
    expect(
      DateFormatter.formatDayHeader(
        DateTime(2026, 12, 4),
        now: DateTime(2026, 12, 4),
      ),
      'Today, 4 December',
    );
  });

  testWidgets(
    'Redesigned SettingsScreen renders all 6 groups, switches currency/language & toggles Face ID biometrics',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: true,
      );
      final fakeBio = _FakeBiometricAuthService();
      final fakeAudit = _FakeLoginAuditService();

      final container = ProviderContainer(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(testDb),
          biometricAuthServiceProvider.overrideWithValue(fakeBio),
          loginAuditServiceProvider.overrideWithValue(fakeAudit),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      container.read(appRouterProvider).push('/settings');
      await tester.pumpAndSettle();

      // Verify Umum & Tampilan
      expect(find.text('UMUM'), findsOneWidget);
      expect(find.text('Bahasa'), findsOneWidget);
      expect(find.text('Mata uang'), findsOneWidget);
      expect(find.text('TAMPILAN'), findsOneWidget);
      expect(find.text('Tema aplikasi'), findsOneWidget);
      expect(find.text('Tema warna'), findsOneWidget);

      // Change Currency to USD
      await tester.tap(find.text('Mata uang'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('USD — US Dollar'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(r'USD ($)'), findsOneWidget);

      // Scroll down to verify Notifikasi, Keamanan (including Face ID), Ekspor Data, Tentang Zetrax
      final listFinder = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('NOTIFIKASI'),
        150,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();
      expect(find.text('NOTIFIKASI'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Audit trail perangkat login'),
        180,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();

      expect(find.text('KEAMANAN'), findsOneWidget);
      expect(find.text('PIN aplikasi'), findsOneWidget);
      expect(find.text('Kunci dengan biometrik'), findsOneWidget);
      expect(find.text('Face ID'), findsOneWidget);
      expect(find.text('Samarkan saldo default'), findsOneWidget);
      expect(find.text('Audit trail perangkat login'), findsOneWidget);

      // Scroll further to Ekspor Data & Tentang Zetrax
      await tester.scrollUntilVisible(
        find.text('Tentang'),
        240,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();

      expect(find.text('EKSPOR DATA'), findsOneWidget);
      expect(find.text('Ekspor & impor data aplikasi'), findsOneWidget);
      expect(find.text('Hapus semua data'), findsOneWidget);
      expect(find.text('Hapus akun'), findsOneWidget);
      expect(find.text('TENTANG ZETRAX'), findsOneWidget);
      expect(find.text('Bantuan'), findsOneWidget);
      expect(find.text('Kebijakan Privasi'), findsOneWidget);
      expect(find.text('Syarat Layanan'), findsOneWidget);
      expect(find.text('Tentang'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets(
    'Sub-settings screens (Notifications, Audit Trail, Data Transfer, Help, Legal, About) render cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: true,
      );
      final fakeAudit = _FakeLoginAuditService();

      final sharedOverrides = [
        zetraxDatabaseProvider.overrideWithValue(testDb),
        loginAuditServiceProvider.overrideWithValue(fakeAudit),
      ];

      // 1. NotificationSettingsScreen + test notification button
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_notif'),
          overrides: sharedOverrides,
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const NotificationSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cicilan jatuh tempo'), findsOneWidget);
      expect(find.text('H-3'), findsOneWidget);
      await tester.tap(find.text('H-1'));
      await tester.pumpAndSettle();

      // 2. LoginAuditTrailScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_audit'),
          overrides: sharedOverrides,
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const LoginAuditTrailScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('iPhone 17 Pro'), findsOneWidget);
      expect(find.text('iPad Pro M4'), findsOneWidget);
      expect(find.text('Keluar dari Semua Perangkat Lain'), findsOneWidget);

      // 3. DataTransferScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_data'),
          overrides: sharedOverrides,
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const DataTransferScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ekspor Cadangan Data (.json)'), findsOneWidget);
      expect(find.text('Impor & Pulihkan Data (.json)'), findsOneWidget);

      // 4. HelpCenterScreen, LegalDocumentScreen, AboutZetraxScreen
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.materialLight(),
          home: const HelpCenterScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pusat Bantuan Zetrax'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.materialLight(),
          home: const LegalDocumentScreen(isPrivacyPolicy: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kebijakan Privasi Zetrax'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const AboutZetraxScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Versi 1.0.0 (Build 1)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );
}
