import 'package:flutter/services.dart';

import '../../data/remote/frankfurter_currency_service.dart';
import 'formatters.dart';

/// Live currency thousand-separator [TextInputFormatter] that automatically inserts
/// the active currency's grouping separator as the user types (e.g. `1.250.000` for IDR/EUR,
/// `1,250.50` for USD/TWD/SGD/MYR/GBP/AUD, `10,000` for JPY/KRW) while preserving cursor position.
class CurrencyThousandInputFormatter extends TextInputFormatter {
  CurrencyThousandInputFormatter({
    this.currencyCodeProvider,
    this.allowDecimalsOverride,
    this.maxIntegerDigits = 12,
  });

  final String Function()? currencyCodeProvider;
  final bool? allowDecimalsOverride;
  final int maxIntegerDigits;

  String get _code =>
      (currencyCodeProvider?.call() ?? CurrencyFormatter.activeCurrencyCode)
          .toUpperCase();

  CurrencyMeta get _meta => FrankfurterCurrencyService.metaOf(_code);

  bool get _allowDecimals => allowDecimalsOverride ?? (_meta.decimals > 0);

  String get _thousandSep => _meta.separator;
  String get _decimalSep => _thousandSep == '.' ? ',' : '.';

  /// Formats a numeric value string or double into the input's formatted representation.
  static String formatNumberForInput(
    double value, {
    String? currencyCode,
  }) {
    if (value <= 0) return '';
    final code = (currencyCode ?? CurrencyFormatter.activeCurrencyCode)
        .toUpperCase();
    final meta = FrankfurterCurrencyService.metaOf(code);
    final allowDec = meta.decimals > 0;
    if (!allowDec || (value - value.roundToDouble()).abs() < 0.005) {
      return CurrencyFormatter.formatDigitsWithDots(
        value.round(),
        separator: meta.separator,
      );
    }
    return CurrencyFormatter.formatDecimalNumber(
      value,
      decimals: meta.decimals,
      thousandSeparator: meta.separator,
    );
  }

  /// Formats a stored base-IDR integer into a formatted display-currency input string.
  static String formatBaseIdrForInput(int baseIdrAmount, {String? currencyCode}) {
    if (baseIdrAmount <= 0) return '';
    final code = (currencyCode ?? CurrencyFormatter.activeCurrencyCode)
        .toUpperCase();
    final rate = CurrencyFormatter.activeRateFromIdr;
    if (code == 'IDR' || rate <= 0 || rate == 1.0) {
      return formatNumberForInput(baseIdrAmount.toDouble(), currencyCode: code);
    }
    return formatNumberForInput(baseIdrAmount * rate, currencyCode: code);
  }

  /// Parses a formatted input string (e.g. `1.250.000`, `1,250.50`, `1.250,50`) into a double.
  static double parseFormattedAmount(String text, {String? currencyCode}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0.0;
    final code = (currencyCode ?? CurrencyFormatter.activeCurrencyCode)
        .toUpperCase();
    final meta = FrankfurterCurrencyService.metaOf(code);
    final thousandSep = meta.separator;
    final decimalSep = thousandSep == '.' ? ',' : '.';

    if (meta.decimals <= 0) {
      final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
      return double.tryParse(digitsOnly) ?? 0.0;
    }

    var normalized = trimmed.replaceAll(thousandSep, '');
    if (decimalSep == ',') {
      normalized = normalized.replaceAll(',', '.');
    }
    normalized = normalized.replaceAll(RegExp(r'[^0-9.]'), '');
    final parts = normalized.split('.');
    final safe = parts.length <= 2
        ? normalized
        : '${parts.first}.${parts.sublist(1).join()}';
    return double.tryParse(safe) ?? 0.0;
  }

  /// Converts a formatted display-currency input string back to base-IDR integer units.
  static int parseFormattedToBaseIdr(String text, {String? currencyCode}) {
    final entered = parseFormattedAmount(text, currencyCode: currencyCode);
    if (entered <= 0) return 0;
    final code = (currencyCode ?? CurrencyFormatter.activeCurrencyCode)
        .toUpperCase();
    final rate = CurrencyFormatter.activeRateFromIdr;
    if (code == 'IDR' || rate <= 0 || rate == 1.0) {
      return entered.round();
    }
    return (entered / rate).round();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = newValue.text;
    if (rawText.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final thousandSep = _thousandSep;
    final decimalSep = _decimalSep;
    final allowDecimals = _allowDecimals;

    // Count significant characters (digits + first decimal separator) before cursor
    final selectionEnd = newValue.selection.end.clamp(0, rawText.length);
    var significantBeforeCursor = 0;
    var seenDecBeforeCursor = false;
    for (var i = 0; i < selectionEnd; i++) {
      final ch = rawText[i];
      if (_isDigit(ch)) {
        significantBeforeCursor++;
      } else if (allowDecimals && ch == decimalSep && !seenDecBeforeCursor) {
        significantBeforeCursor++;
        seenDecBeforeCursor = true;
      }
    }

    // Extract clean integer & optional fractional digits
    final intBuf = StringBuffer();
    final fracBuf = StringBuffer();
    var hasDecimal = false;

    for (var i = 0; i < rawText.length; i++) {
      final ch = rawText[i];
      if (_isDigit(ch)) {
        if (!hasDecimal) {
          if (intBuf.length < maxIntegerDigits) {
            intBuf.write(ch);
          }
        } else {
          if (fracBuf.length < _meta.decimals) {
            fracBuf.write(ch);
          }
        }
      } else if (allowDecimals && ch == decimalSep && !hasDecimal) {
        hasDecimal = true;
      }
    }

    var intDigits = intBuf.toString();
    // Strip redundant leading zeros (keep single '0' if decimal follows or only zeros)
    if (intDigits.length > 1) {
      final stripped = intDigits.replaceFirst(RegExp(r'^0+'), '');
      final removedZeros = intDigits.length - (stripped.isEmpty ? 1 : stripped.length);
      intDigits = stripped.isEmpty ? '0' : stripped;
      significantBeforeCursor = (significantBeforeCursor - removedZeros).clamp(0, 99);
    } else if (intDigits.isEmpty && hasDecimal) {
      intDigits = '0';
      significantBeforeCursor++;
    }

    if (intDigits.isEmpty && !hasDecimal) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final intVal = int.tryParse(intDigits) ?? 0;
    final formattedInt = CurrencyFormatter.formatDigitsWithDots(
      intVal,
      separator: thousandSep,
    );
    final formatted = hasDecimal
        ? '$formattedInt$decimalSep${fracBuf.toString()}'
        : formattedInt;

    // Map significantBeforeCursor back to exact offset in formatted string
    var newCursor = 0;
    var counted = 0;
    while (newCursor < formatted.length && counted < significantBeforeCursor) {
      final ch = formatted[newCursor];
      if (_isDigit(ch) || (allowDecimals && ch == decimalSep)) {
        counted++;
      }
      newCursor++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }

  static bool _isDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }
}
