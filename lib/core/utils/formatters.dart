class ZetraxCurrencyInfo {
  const ZetraxCurrencyInfo({
    required this.code,
    required this.symbol,
    required this.name,
    required this.separator,
  });

  final String code;
  final String symbol;
  final String name;
  final String separator;
}

/// High-performance currency & localized date formatters matching Figma `Zetrax-UIUX`.
/// Uses deterministic integer formatting so 60–120fps count-up animations allocate minimal objects
/// and never fail on uninitialized locale tables in tests.
abstract final class CurrencyFormatter {
  /// Unicode minus sign (`−`, U+2212) used throughout Zetrax Figma designs (`−Rp 35.000`).
  static const String unicodeMinus = '\u2212';

  static const List<ZetraxCurrencyInfo> supportedCurrencies = <ZetraxCurrencyInfo>[
    ZetraxCurrencyInfo(code: 'IDR', symbol: 'Rp ', name: 'Rupiah Indonesia', separator: '.'),
    ZetraxCurrencyInfo(code: 'USD', symbol: r'$', name: 'US Dollar', separator: ','),
    ZetraxCurrencyInfo(code: 'TWD', symbol: r'NT$', name: 'New Taiwan Dollar (NTD)', separator: ','),
    ZetraxCurrencyInfo(code: 'SGD', symbol: r'S$', name: 'Singapore Dollar', separator: ','),
    ZetraxCurrencyInfo(code: 'MYR', symbol: 'RM ', name: 'Malaysian Ringgit', separator: ','),
    ZetraxCurrencyInfo(code: 'EUR', symbol: '€', name: 'Euro', separator: '.'),
    ZetraxCurrencyInfo(code: 'JPY', symbol: '¥', name: 'Japanese Yen', separator: ','),
    ZetraxCurrencyInfo(code: 'GBP', symbol: '£', name: 'British Pound', separator: ','),
    ZetraxCurrencyInfo(code: 'AUD', symbol: r'A$', name: 'Australian Dollar', separator: ','),
  ];

  static String _activeCurrencyCode = 'IDR';
  static double _activeRateFromIdr = 1.0;

  static String get activeCurrencyCode => _activeCurrencyCode;
  static double get activeRateFromIdr => _activeRateFromIdr;

  static ZetraxCurrencyInfo get activeCurrency => byCode(_activeCurrencyCode);

  static ZetraxCurrencyInfo byCode(String code) {
    for (final c in supportedCurrencies) {
      if (c.code == code) return c;
    }
    return supportedCurrencies.first;
  }

  /// Sets the active display currency and optional Frankfurter conversion rate from IDR.
  /// When [rateFromIdr] is `null`, defaults to `1.0` (symbol-only formatting).
  static void setActiveCurrency(String code, {double? rateFromIdr}) {
    final resolved = byCode(code).code;
    _activeCurrencyCode = resolved;
    _activeRateFromIdr = resolved == 'IDR' ? 1.0 : (rateFromIdr ?? 1.0);
  }

  /// Formats integer base-IDR monetary value using the active currency & live Frankfurter rate:
  /// - `1250000` (IDR) -> `Rp 1.250.000`
  /// - `-35000` (IDR) -> `−Rp 35.000`
  /// - `3500000` with `showPlus: true` -> `+Rp 3.500.000`
  static String formatRupiah(
    int amount, {
    bool showPlus = false,
    bool forceMinus = false,
    bool hidden = false,
    String? currencyCode,
    double? rateOverride,
  }) {
    final info = currencyCode != null ? byCode(currencyCode) : activeCurrency;
    if (hidden) {
      return '${info.symbol}\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022';
    }
    final isNegative = amount < 0 || (forceMinus && amount > 0);
    final effectiveRate = currencyCode != null
        ? (rateOverride ?? 1.0)
        : (rateOverride ?? _activeRateFromIdr);

    final String formattedNumber;
    if (effectiveRate == 1.0 || info.code == 'IDR' || info.code == 'JPY') {
      final scaled = (amount.abs() * effectiveRate).round();
      formattedNumber = formatDigitsWithDots(scaled, separator: info.separator);
    } else {
      final scaled = amount.abs() * effectiveRate;
      formattedNumber = formatDecimalNumber(
        scaled,
        decimals: 2,
        thousandSeparator: info.separator,
      );
    }

    if (isNegative) {
      return '$unicodeMinus${info.symbol}$formattedNumber';
    }
    if (showPlus && amount.abs() > 0) {
      return '+${info.symbol}$formattedNumber';
    }
    return '${info.symbol}$formattedNumber';
  }

  /// Formats a floating-point monetary value with configurable decimals & thousand grouping.
  static String formatDecimalNumber(
    double value, {
    int decimals = 2,
    String thousandSeparator = ',',
  }) {
    final absVal = value.abs();
    if (decimals <= 0) {
      return formatDigitsWithDots(absVal.round(), separator: thousandSeparator);
    }
    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = int.tryParse(parts.first) ?? 0;
    final decSeparator = thousandSeparator == '.' ? ',' : '.';
    return '${formatDigitsWithDots(intPart, separator: thousandSeparator)}$decSeparator${parts[1]}';
  }

  /// Formats an arbitrary double amount with currency symbol & decimals (used by Currency Converter).
  static String formatCurrencyValue(
    double value, {
    required String symbol,
    int decimals = 2,
    String thousandSeparator = ',',
  }) {
    final sign = value < 0 ? unicodeMinus : '';
    final formatted = formatDecimalNumber(
      value.abs(),
      decimals: decimals,
      thousandSeparator: thousandSeparator,
    );
    return '$sign$symbol$formatted';
  }

  /// Formats integer Rupiah with explicit `+` or `−` sign (`+Rp 1.250.000`, `−Rp 35.000`).
  static String formatSignedRupiah(int amount) =>
      formatRupiah(amount, showPlus: true);

  /// Formats raw digits with thousand separators (`35000` -> `35.000`).
  static String formatDigitsWithDots(int value, {String separator = '.'}) {
    final raw = value.abs().toString();
    if (raw.length <= 3) return raw;
    final buffer = StringBuffer();
    final firstGroupLen = raw.length % 3;
    if (firstGroupLen > 0) {
      buffer.write(raw.substring(0, firstGroupLen));
    }
    for (var i = firstGroupLen; i < raw.length; i += 3) {
      if (buffer.isNotEmpty) buffer.write(separator);
      buffer.write(raw.substring(i, i + 3));
    }
    return buffer.toString();
  }

  /// Compact chart axis formatter matching Figma (`1,5 jt`, `1 jt`, `500 rb` in ID; `1.5M`, `500K` in EN).
  static String formatCompactIdr(num value) {
    final absVal = value.abs();
    final prefix = value < 0 ? unicodeMinus : '';
    final isEn = DateFormatter.activeLocale == 'en';
    if (absVal >= 1000000000) {
      final m = absVal / 1000000000;
      return isEn
          ? '$prefix${_trimDecimalEn(m)}B'
          : '$prefix${_trimDecimalId(m)} M';
    }
    if (absVal >= 1000000) {
      final jt = absVal / 1000000;
      return isEn
          ? '$prefix${_trimDecimalEn(jt)}M'
          : '$prefix${_trimDecimalId(jt)} jt';
    }
    if (absVal >= 1000) {
      final rb = (absVal / 1000).round();
      return isEn ? '$prefix${rb}K' : '$prefix$rb rb';
    }
    return '$prefix${absVal.round()}';
  }

  static String _trimDecimalId(double v) {
    final rounded = (v * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return rounded.toInt().toString();
    }
    return rounded.toStringAsFixed(1).replaceAll('.', ',');
  }

  static String _trimDecimalEn(double v) {
    final rounded = (v * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return rounded.toInt().toString();
    }
    return rounded.toStringAsFixed(1);
  }
}

abstract final class DateFormatter {
  static String _activeLocale = 'id';
  static String get activeLocale => _activeLocale;

  static void setActiveLocale(String localeCode) {
    _activeLocale = localeCode == 'en' ? 'en' : 'id';
  }

  static bool get _isEn => _activeLocale == 'en';

  static const List<String> _monthsFullEn = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _monthsShortEn = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _weekdaysFullEn = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _monthsFull = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _monthsShort = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _weekdaysFull = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> weekdaysShort = <String>[
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> weekdaysShortEn = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static List<String> get localizedWeekdaysShort =>
      _isEn ? weekdaysShortEn : weekdaysShort;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Sticky day header: `Hari ini, 2 Desember`, `Kemarin, 1 Desember`, `Senin, 30 November`
  static String formatDayHeader(DateTime date, {DateTime? now}) {
    final ref = dateOnly(now ?? DateTime.now());
    final target = dateOnly(date);
    final diffDays = ref.difference(target).inDays;
    final monthsFull = _isEn ? _monthsFullEn : _monthsFull;
    final weekdaysFull = _isEn ? _weekdaysFullEn : _weekdaysFull;
    final dayMonth = '${target.day} ${monthsFull[target.month - 1]}';

    if (diffDays == 0) {
      return _isEn ? 'Today, $dayMonth' : 'Hari ini, $dayMonth';
    }
    if (diffDays == 1) {
      return _isEn ? 'Yesterday, $dayMonth' : 'Kemarin, $dayMonth';
    }
    final weekday = weekdaysFull[target.weekday - 1];
    if (target.year != ref.year) {
      return '$weekday, $dayMonth ${target.year}';
    }
    return '$weekday, $dayMonth';
  }

  /// Full localized date with weekday: `Senin, 1 Januari 2026` / `Monday, 1 January 2026`
  static String formatFullDate(DateTime date) {
    final weekdaysFull = _isEn ? _weekdaysFullEn : _weekdaysFull;
    final monthsFull = _isEn ? _monthsFullEn : _monthsFull;
    return '${weekdaysFull[date.weekday - 1]}, ${date.day} ${monthsFull[date.month - 1]} ${date.year}';
  }

  /// Month & Year label: `Desember 2026`
  static String formatMonthYear(DateTime date) {
    final monthsFull = _isEn ? _monthsFullEn : _monthsFull;
    return '${monthsFull[date.month - 1]} ${date.year}';
  }

  /// Short form date: `2 Des 2026`
  static String formatShortDate(DateTime date) {
    final monthsShort = _isEn ? _monthsShortEn : _monthsShort;
    return '${date.day} ${monthsShort[date.month - 1]} ${date.year}';
  }

  /// Short day + month: `30 Nov`
  static String formatDayShortMonth(DateTime date) {
    final monthsShort = _isEn ? _monthsShortEn : _monthsShort;
    return '${date.day} ${monthsShort[date.month - 1]}';
  }

  /// Indonesian 24h dot time: `12.30`
  static String formatTimeDot(DateTime date) {
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$hh.$mm';
  }

  static String formatTimeOnly(DateTime date) => formatTimeDot(date);

  /// Detail timestamp: `2 Desember 2026 • 12.30`
  static String formatDetailDateTime(DateTime date) {
    final monthsFull = _isEn ? _monthsFullEn : _monthsFull;
    return '${date.day} ${monthsFull[date.month - 1]} ${date.year} \u2022 ${formatTimeDot(date)}';
  }

  /// Compact subtitle timestamp for dashboard recent list (`12.30`, `Kemarin`, `30 Nov`)
  static String formatRelativeOrTime(DateTime date, {DateTime? now}) {
    final ref = dateOnly(now ?? DateTime.now());
    final target = dateOnly(date);
    final diffDays = ref.difference(target).inDays;
    if (diffDays == 0) return formatTimeDot(date);
    if (diffDays == 1) return _isEn ? 'Yesterday' : 'Kemarin';
    return formatDayShortMonth(date);
  }
}
