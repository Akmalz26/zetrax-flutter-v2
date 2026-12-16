import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/app/router.dart';
import 'package:zetrax/core/theme/app_theme.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/remote/password_reset_gateway.dart';
import 'package:zetrax/features/ai/presentation/ai_assistant_screen.dart';
import 'package:zetrax/features/auth/presentation/auth_screen.dart';
import 'package:zetrax/features/auth/presentation/forgot_password_screen.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

class _FakePasswordResetGateway implements PasswordResetGateway {
  final Set<String> registeredEmails = const {'terdaftar@zetrax.id'};
  final String validOtp = '123456';
  int sendCount = 0;
  String? updatedPassword;

  @override
  Future<bool> isEmailRegistered(String email) async {
    return registeredEmails.contains(email.trim().toLowerCase());
  }

  @override
  Future<void> sendRecoveryOtp(String email) async {
    sendCount++;
  }

  @override
  Future<void> verifyRecoveryOtp({
    required String email,
    required String otp,
  }) async {
    if (otp.trim() != validOtp) {
      throw Exception('Invalid OTP');
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    updatedPassword = newPassword;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('OtpResendCooldownManager escalates cooldown progressively', () async {
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(1), 30);
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(2), 60);
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(3), 120);
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(4), 240);
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(5), 300);
    expect(OtpResendCooldownManager.cooldownSecondsForAttempt(8), 300);

    var now = DateTime(2026, 12, 4, 10, 0, 0);
    final manager = OtpResendCooldownManager(clock: () => now);

    final first = await manager.recordSend('user@zetrax.id');
    expect(first.attempts, 1);
    expect(first.cooldownSeconds, 30);

    now = now.add(const Duration(seconds: 31));
    final second = await manager.recordSend('user@zetrax.id');
    expect(second.attempts, 2);
    expect(second.cooldownSeconds, 60);

    now = now.add(const Duration(seconds: 61));
    final third = await manager.recordSend('user@zetrax.id');
    expect(third.attempts, 3);
    expect(third.cooldownSeconds, 120);

    await manager.clear('user@zetrax.id');
    final reset = await manager.readState('user@zetrax.id');
    expect(reset.attempts, 0);
    expect(reset.remainingSeconds, 0);
  });

  testWidgets(
    'Register screen uses Checkbox (not Switch) and validates confirm password',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const AuthScreen(initialRegister: true),
          ),
        ),
      );

      expect(find.byType(Checkbox), findsOneWidget);
      expect(find.byType(AdaptiveSwitch), findsNothing);
      expect(find.text('Konfirmasi kata sandi'), findsOneWidget);

      // Fill name, email, password, and mismatched confirm password
      await tester.enterText(find.byType(TextField).at(0), 'Raka Pratama');
      await tester.enterText(find.byType(TextField).at(1), 'raka@zetrax.id');
      await tester.enterText(find.byType(TextField).at(2), 'Rahasia123!');
      await tester.enterText(find.byType(TextField).at(3), 'BedaSandi123!');
      await tester.pump();

      await tester.ensureVisible(find.text('Buat Akun'));
      await tester.tap(find.text('Buat Akun'));
      await tester.pump();

      expect(
        find.text('Konfirmasi kata sandi tidak cocok.'),
        findsOneWidget,
      );

      // Fix confirm password, leave Checkbox unchecked -> must require consent
      await tester.enterText(find.byType(TextField).at(3), 'Rahasia123!');
      await tester.pump();
      await tester.tap(find.text('Buat Akun'));
      await tester.pump();

      expect(
        find.text('Setujui Syarat Layanan & Kebijakan Privasi.'),
        findsOneWidget,
      );

      // Tick checkbox -> clears consent block
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final cb = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(cb.value, isTrue);
    },
  );

  testWidgets(
    'ForgotPasswordScreen checks registered email, enforces escalating OTP cooldown, alerts wrong OTP, and routes to new password',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeGateway = _FakePasswordResetGateway();
      var fakeNow = DateTime(2026, 12, 4, 10, 0, 0);
      final fakeCooldown = OtpResendCooldownManager(clock: () => fakeNow);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            passwordResetGatewayProvider.overrideWithValue(fakeGateway),
            otpResendCooldownProvider.overrideWithValue(fakeCooldown),
          ],
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const ForgotPasswordScreen(),
          ),
        ),
      );

      // 1. Unregistered email must NOT advance and shows "Email tidak terdaftar"
      await tester.enterText(
        find.byType(TextField).first,
        'belumdaftar@example.com',
      );
      await tester.tap(find.text('Kirim Kode OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Email tidak terdaftar'), findsWidgets);
      expect(find.text('Verifikasi OTP 6 Digit'), findsNothing);
      expect(fakeGateway.sendCount, 0);

      // 2. Registered email advances to 6-digit OTP step with 00:30 countdown
      await tester.enterText(
        find.byType(TextField).first,
        'terdaftar@zetrax.id',
      );
      await tester.tap(find.text('Kirim Kode OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Verifikasi OTP 6 Digit'), findsOneWidget);
      expect(find.text('Kirim ulang dalam 00:30'), findsOneWidget);
      expect(fakeGateway.sendCount, 1);

      // Wait out 30s cooldown, click resend -> escalates to 01:00
      fakeNow = fakeNow.add(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kirim ulang'));
      await tester.pumpAndSettle();

      expect(fakeGateway.sendCount, 2);
      expect(find.text('Kirim ulang dalam 01:00'), findsOneWidget);

      // 3. Wrong 6-digit OTP -> displays "OTP salah" and stays on OTP step
      await tester.enterText(
        find.byKey(const ValueKey('otp_input_field')),
        '000000',
      );
      await tester.pump();
      await tester.tap(find.text('Verifikasi OTP'));
      await tester.pumpAndSettle();

      expect(find.text('OTP salah'), findsWidgets);
      expect(find.text('Verifikasi OTP 6 Digit'), findsOneWidget);

      // 4. Correct 6-digit OTP -> navigates to New Password screen
      await tester.enterText(
        find.byKey(const ValueKey('otp_input_field')),
        '123456',
      );
      await tester.pump();
      await tester.tap(find.text('Verifikasi OTP'));
      await tester.pumpAndSettle();

      expect(find.text('Masukkan Kata Sandi Baru'), findsOneWidget);

      // 5. Submit matching new password -> calls updatePassword
      await tester.enterText(find.byType(TextField).at(0), 'SandiBaru99!');
      await tester.enterText(find.byType(TextField).at(1), 'SandiBaru99!');
      await tester.pump();
      await tester.tap(find.text('Simpan Kata Sandi Baru'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(fakeGateway.updatedPassword, 'SandiBaru99!');
    },
  );

  testWidgets(
    'Guest mode starts completely empty, allows Manual transactions, and blocks AI Assistant & other features',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: false,
      );
      final container = ProviderContainer(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(testDb),
          isGuestModeProvider.overrideWithValue(true),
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

      // 1. Clean empty slate: Rp 0 balance, Halo Tamu, zero demo transactions
      expect(find.text('Halo, Tamu'), findsOneWidget);
      expect(find.text('Rp 0'), findsWidgets);
      expect(find.text('Makan siang'), findsNothing);

      // 2. Tapping Insight Asisten AI in Guest mode shows Login Diperlukan dialog
      await tester.tap(find.text('Insight Asisten AI'));
      await tester.pumpAndSettle();
      expect(find.text('Login Diperlukan'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();

      // 3. Direct navigation to /ai-assistant in Guest mode shows locked screen
      container.read(appRouterProvider).push('/ai-assistant');
      await tester.pumpAndSettle();
      expect(find.byType(AiAssistantScreen), findsOneWidget);
      expect(find.text('Asisten AI Memerlukan Login'), findsOneWidget);
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();

      // 4. Guest user CAN add a manual transaction even when starting with 0 wallets!
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      expect(find.text('Mulai cerita keuanganmu'), findsOneWidget);

      await tester.tap(find.text('Tambah transaksi'));
      await tester.pumpAndSettle();

      // Transfer tab inside form is blocked for Guest
      await tester.tap(find.text('Transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Login Diperlukan'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();

      // Switch to Pemasukan (since clean Guest wallet starts at Rp 0) and save 35.000
      await tester.tap(find.text('Pemasukan'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('tx_amount_input')),
        '35000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(find.text('1 transaksi'), findsOneWidget);

      // 5. Guest user is blocked on Budgets & Wallets management
      await tester.tap(find.text('Anggaran').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buat anggaran'));
      await tester.pumpAndSettle();
      expect(find.text('Login Diperlukan'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dompet').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Dompet baru'));
      await tester.pumpAndSettle();
      expect(find.text('Login Diperlukan'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );
}
