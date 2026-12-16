import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/core/theme/app_theme.dart';
import 'package:zetrax/core/utils/formatters.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/remote/frankfurter_currency_service.dart';
import 'package:zetrax/features/currency/presentation/currency_converter_screen.dart';
import 'package:zetrax/features/transactions/presentation/widgets/custom_numeric_keypad.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CurrencyFormatter.setActiveCurrency('IDR');
  });

  tearDown(() {
    CurrencyFormatter.setActiveCurrency('IDR');
  });

  test('FrankfurterCurrencyService parses latest rates, caches offline, and fetches 30-day history', () async {
    final mockHttp = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('open.er-api.com')) {
        return http.Response(
          jsonEncode({
            'result': 'success',
            'base_code': 'IDR',
            'rates': {'TWD': 0.0018},
          }),
          200,
        );
      }
      final path = request.url.path;
      if (path.endsWith('/latest')) {
        return http.Response(
          jsonEncode({
            'amount': 1.0,
            'base': 'IDR',
            'date': '2026-12-03',
            'rates': {
              'USD': 0.0000625,
              'SGD': 0.0000835,
              'EUR': 0.0000580,
              'JPY': 0.00950,
            },
          }),
          200,
        );
      }
      // Time-series historical response
      return http.Response(
        jsonEncode({
          'amount': 1.0,
          'base': 'USD',
          'start_date': '2026-11-04',
          'end_date': '2026-12-03',
          'rates': {
            '2026-11-04': {'IDR': 15900},
            '2026-11-18': {'IDR': 16050},
            '2026-12-03': {'IDR': 16000},
          },
        }),
        200,
      );
    });

    final service = FrankfurterCurrencyService(httpClient: mockHttp);
    final latest = await service.fetchLatestRates(
      base: 'IDR',
      forceRefresh: true,
    );

    expect(latest.base, 'IDR');
    expect(latest.date, '2026-12-03');
    expect(latest.isFromCache, isFalse);
    expect(
      latest.convert(amount: 1600000, from: 'IDR', to: 'USD'),
      closeTo(100.0, 0.01),
    );
    expect(
      latest.convert(amount: 1000000, from: 'IDR', to: 'TWD'),
      closeTo(1800.0, 0.1),
    );
    expect(
      latest.convert(amount: 100, from: 'USD', to: 'IDR'),
      closeTo(1600000.0, 1.0),
    );

    // Offline cache must be readable
    final cached = await service.readCachedRates(base: 'IDR');
    expect(cached, isNotNull);
    expect(cached!.date, '2026-12-03');

    // Historical trend parsing
    final history = await service.fetchHistoricalRates(
      from: 'USD',
      to: 'IDR',
      days: 30,
    );
    expect(history.length, 3);
    expect(history.first.rate, 15900);
    expect(history.last.rate, 16000);
  });

  testWidgets(
    'CurrencyConverterScreen converts IDR -> USD live, swaps currencies, and displays trend chart',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/latest')) {
          return http.Response(
            jsonEncode({
              'amount': 1.0,
              'base': 'IDR',
              'date': '2026-12-03',
              'rates': {
                'USD': 0.0000625, // 1 USD = Rp 16.000
                'SGD': 0.0000835,
                'MYR': 0.000275,
                'EUR': 0.0000580,
                'JPY': 0.0095,
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'amount': 1.0,
            'base': 'USD',
            'rates': {
              '2026-11-10': {'IDR': 15800},
              '2026-11-20': {'IDR': 15950},
              '2026-12-03': {'IDR': 16000},
            },
          }),
          200,
        );
      });

      final service = FrankfurterCurrencyService(httpClient: mockHttp);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            frankfurterCurrencyServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            theme: AppTheme.materialLight(),
            home: const CurrencyConverterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default amount is 1.000.000 IDR -> at 0.0000625 = $62.50
      expect(find.text('Konversi Mata Uang'), findsOneWidget);
      expect(find.text(r'$62.50'), findsWidgets);
      expect(find.text('Tren Kurs USD → IDR'), findsOneWidget);

      // Swap IDR <-> USD -> defaults to 100 USD -> Rp 1.600.000
      await tester.tap(find.byKey(const ValueKey('swap_currencies_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Rp 1.600.000'), findsWidgets);

      // Change input to 50 USD -> Rp 800.000
      await tester.enterText(
        find.byKey(const ValueKey('converter_amount_field')),
        '50',
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp 800.000'), findsWidgets);
    },
  );

  testWidgets(
    'Manual transaction in non-IDR currency (TWD) uses native keyboard and saves exact entered value',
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
        overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
      );

      // Switch primary currency to TWD (fallback rate 0.001786) & create a clean wallet
      await container
          .read(financeRepositoryProvider)
          .updateUserPreferences(primaryCurrency: 'TWD');
      await container.read(financeRepositoryProvider).createWallet(
            name: 'Dompet Taiwan',
            type: 'cash',
            iconSymbol: 'banknote.fill',
            colorValue: 0xFF136F46,
            initialBalance: 0,
            isDefault: true,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah transaksi'));
      await tester.pumpAndSettle();

      // Must NOT render app custom keypad; must use native device keyboard TextField
      expect(find.byType(CustomNumericKeypad), findsNothing);
      expect(find.byKey(const ValueKey('tx_amount_input')), findsOneWidget);

      // Switch to Pemasukan and type exact 500 NTD
      await tester.tap(find.text('Pemasukan'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('tx_amount_input')),
        '500',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      // Must display exact +NT$500.00 matching user's input!
      expect(find.text(r'+NT$500.00'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );
}
