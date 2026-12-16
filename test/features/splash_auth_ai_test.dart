import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/remote/supabase_sync_service.dart';
import 'package:zetrax/data/remote/zetrax_ai_service.dart';
import 'package:zetrax/features/auth/presentation/auth_screen.dart';
import 'package:zetrax/shared/providers/app_providers.dart';
import 'package:zetrax/shared/widgets/zetrax_brand_logo.dart';

void main() {
  test('SupabaseSyncService scopes demo IDs per user while preserving UUIDs', () {
    const uid = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890';
    const uuidRow = '550e8400-e29b-41d4-a716-446655440000';

    expect(SupabaseSyncService.toRemoteId('wallet_bca', uid), 'a1b2c3d4_wallet_bca');
    expect(
      SupabaseSyncService.toLocalId('a1b2c3d4_wallet_bca', uid),
      'wallet_bca',
    );
    expect(SupabaseSyncService.toRemoteId(uuidRow, uid), uuidRow);
    expect(SupabaseSyncService.toLocalId(uuidRow, uid), uuidRow);
  });

  test('ZetraxAiService builds structured context and parses rolling model replies', () async {
    final testDb = ZetraxDatabase.forTesting(
      NativeDatabase.memory(),
      seedDemoOnCreate: true,
    );

    final mockHttp = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final mode = body['mode'] as String;
      if (mode == 'parse_voice') {
        return http.Response(
          jsonEncode({
            'result': {
              'type': 'expense',
              'amount': 28000,
              'categoryId': 'cat_food',
              'walletHint': 'GoPay',
              'title': 'Kopi Susu',
              'note': 'Input suara',
              'confidence': 0.96,
            },
            'modelUsed': 'gemini-3.5-flash-lite',
            'modelDisplayName': 'Gemini 3.5 Flash Lite',
            'rolledFrom': ['Gemini 2.5 Flash Lite (429)'],
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'reply': 'Total saldo Anda Rp 1.250.000.',
          'modelUsed': 'gemini-3.5-flash',
          'modelDisplayName': 'Gemini 3.5 Flash',
          'rolledFrom': ['Gemini 3 Flash (429)'],
        }),
        200,
      );
    });

    final ai = ZetraxAiService(httpClient: mockHttp);
    final ctx = await ai.buildStructuredContext(testDb);
    expect(ctx['totalBalance'], 1250000);
    expect(ctx.containsKey('email'), isFalse);

    final voice = await ai.parseVoiceTranscript(
      transcript: 'Beli kopi susu 28 ribu pakai GoPay',
      walletNames: ['BCA utama', 'GoPay'],
    );
    expect(voice.amount, 28000);
    expect(voice.walletHint, 'GoPay');
    expect(voice.modelDisplayName, 'Gemini 3.5 Flash Lite');

    final chat = await ai.sendChatMessage(
      message: 'Berapa saldoku?',
      financialContext: ctx,
    );
    expect(chat.reply, contains('Rp 1.250.000'));
    expect(chat.rolledFrom, contains('Gemini 3 Flash (429)'));

    await testDb.close();
  });

  testWidgets('SplashScreen renders adaptive logo and routes to Beranda < 1.2s', (
    WidgetTester tester,
  ) async {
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(testDb),
          enableBootSplashProvider.overrideWithValue(true),
        ],
        child: const ZetraxApp(),
      ),
    );

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ZetraxBrandLogo), findsOneWidget);
    expect(find.text('Kelola uang dengan tenang & cerdas'), findsOneWidget);

    // Advance past 950ms splash timer
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('Halo, Al'), findsOneWidget);
    expect(find.text('Insight Asisten AI'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await testDb.close();
  });

  testWidgets('AuthScreen validates password length and renders in Dark Mode', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const AuthScreen(initialRegister: true),
        ),
      ),
    );

    expect(find.byType(ZetraxBrandLogo), findsOneWidget);
    expect(find.text('Buat Akun Zetrax'), findsOneWidget);

    // Enter valid email but short password (< 8 chars)
    await tester.enterText(find.byType(TextField).at(0), 'Raka');
    await tester.enterText(find.byType(TextField).at(1), 'raka@zetrax.id');
    await tester.enterText(find.byType(TextField).at(2), '12345');
    await tester.pump();

    await tester.ensureVisible(find.text('Buat Akun'));
    await tester.tap(find.text('Buat Akun'));
    await tester.pump();

    expect(
      find.text('Kata sandi minimal terdiri dari 8 karakter.'),
      findsOneWidget,
    );
  });
}
