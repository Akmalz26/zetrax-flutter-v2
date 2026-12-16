import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zetrax/core/utils/currency_input_formatter.dart';
import 'package:zetrax/core/utils/formatters.dart';

void main() {
  group('CurrencyFormatter', () {
    test('formats standard Rupiah amounts with thousand dots', () {
      expect(CurrencyFormatter.formatRupiah(0), 'Rp 0');
      expect(CurrencyFormatter.formatRupiah(35000), 'Rp 35.000');
      expect(CurrencyFormatter.formatRupiah(1250000), 'Rp 1.250.000');
    });

    test('formats signed and masked Rupiah amounts matching Figma', () {
      expect(
        CurrencyFormatter.formatRupiah(3500000, showPlus: true),
        '+Rp 3.500.000',
      );
      expect(
        CurrencyFormatter.formatRupiah(-35000),
        '\u2212Rp 35.000',
      );
      expect(
        CurrencyFormatter.formatRupiah(28000, forceMinus: true),
        '\u2212Rp 28.000',
      );
      expect(
        CurrencyFormatter.formatRupiah(1250000, hidden: true),
        'Rp \u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
      );
    });

    test('formats compact Indonesian chart axis labels', () {
      expect(CurrencyFormatter.formatCompactIdr(500000), '500 rb');
      expect(CurrencyFormatter.formatCompactIdr(1000000), '1 jt');
      expect(CurrencyFormatter.formatCompactIdr(1500000), '1,5 jt');
    });

    test('CurrencyThousandInputFormatter auto-formats per currency and parses accurately', () {
      final idrFormatter = CurrencyThousandInputFormatter(
        currencyCodeProvider: () => 'IDR',
      );
      final idrRes = idrFormatter.formatEditUpdate(
        const TextEditingValue(text: '125000'),
        const TextEditingValue(
          text: '1250000',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(idrRes.text, '1.250.000');
      expect(idrRes.selection.baseOffset, 9);
      expect(
        CurrencyThousandInputFormatter.parseFormattedAmount(
          idrRes.text,
          currencyCode: 'IDR',
        ),
        1250000.0,
      );

      final twdFormatter = CurrencyThousandInputFormatter(
        currencyCodeProvider: () => 'TWD',
      );
      final twdRes = twdFormatter.formatEditUpdate(
        const TextEditingValue(text: '1,250.5'),
        const TextEditingValue(
          text: '1250.55',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(twdRes.text, '1,250.55');
      expect(
        CurrencyThousandInputFormatter.parseFormattedAmount(
          twdRes.text,
          currencyCode: 'TWD',
        ),
        1250.55,
      );

      final eurFormatter = CurrencyThousandInputFormatter(
        currencyCodeProvider: () => 'EUR',
      );
      final eurRes = eurFormatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '2500,75',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(eurRes.text, '2.500,75');
      expect(
        CurrencyThousandInputFormatter.parseFormattedAmount(
          eurRes.text,
          currencyCode: 'EUR',
        ),
        2500.75,
      );
    });
  });

  group('DateFormatter', () {
    test('formats relative day headers and timestamps in Indonesian', () {
      final ref = DateTime(2026, 12, 2, 12, 30);
      expect(
        DateFormatter.formatDayHeader(DateTime(2026, 12, 2), now: ref),
        'Hari ini, 2 Desember',
      );
      expect(
        DateFormatter.formatDayHeader(DateTime(2026, 12, 1), now: ref),
        'Kemarin, 1 Desember',
      );
      expect(
        DateFormatter.formatDayHeader(DateTime(2026, 11, 30), now: ref),
        'Senin, 30 November',
      );
      expect(
        DateFormatter.formatDetailDateTime(ref),
        '2 Desember 2026 \u2022 12.30',
      );
    });
  });
}
