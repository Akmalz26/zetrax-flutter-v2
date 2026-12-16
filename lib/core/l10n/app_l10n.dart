import 'package:flutter/widgets.dart';

import '../utils/formatters.dart';

/// InheritedWidget that notifies all descendants whenever the user changes
/// the app language in Settings (`id` <-> `en`), triggering instant rebuilds
/// across tabs, pushed screens, dialogs, and sheets.
class AppLocaleScope extends InheritedWidget {
  const AppLocaleScope({
    super.key,
    required this.localeCode,
    required super.child,
  });

  final String localeCode;

  static AppLocaleScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppLocaleScope>();
  }

  @override
  bool updateShouldNotify(AppLocaleScope oldWidget) =>
      oldWidget.localeCode != localeCode;
}

/// Convenience localization helpers available on every [BuildContext].
/// Calling [tr], [isEn], [localeCode], [categoryLabel], or [walletTypeLabel]
/// automatically registers a dependency on [AppLocaleScope] so the widget
/// rebuilds immediately when the language changes.
extension ZetraxL10nContext on BuildContext {
  String get localeCode =>
      AppLocaleScope.maybeOf(this)?.localeCode ?? DateFormatter.activeLocale;

  bool get isEn => localeCode == 'en';

  /// Returns [en] when English is active, otherwise [id].
  String tr(String id, String en) => isEn ? en : id;

  /// Translates built-in Indonesian category names to English when English is active.
  String categoryLabel(String name) {
    if (!isEn) return name;
    return _categoryEnMap[name.toLowerCase().trim()] ?? name;
  }

  /// Translates wallet type identifiers (`bank`, `ewallet`, `cash`, `credit`).
  String walletTypeLabel(String type) {
    switch (type.toLowerCase().trim()) {
      case 'bank':
      case 'rekening bank':
        return tr('Rekening Bank', 'Bank Account');
      case 'ewallet':
      case 'e-wallet':
      case 'dompet digital':
        return 'E-Wallet';
      case 'cash':
      case 'tunai':
        return tr('Tunai', 'Cash');
      case 'credit':
      case 'kartu kredit':
        return tr('Kartu Kredit', 'Credit Card');
      case 'investment':
      case 'investasi':
        return tr('Investasi', 'Investment');
      case 'savings':
      case 'tabungan':
        return tr('Tabungan', 'Savings');
      default:
        return type;
    }
  }
}

/// Static lookup helper for places without a [BuildContext] (e.g. controllers, formatters).
abstract final class AppL10n {
  static bool get isEn => DateFormatter.activeLocale == 'en';
  static String tr(String id, String en) => isEn ? en : id;

  static String categoryLabel(String name) {
    if (!isEn) return name;
    return _categoryEnMap[name.toLowerCase().trim()] ?? name;
  }
}

const Map<String, String> _categoryEnMap = <String, String>{
  'makan & minum': 'Food & Drink',
  'makanan & minuman': 'Food & Drink',
  'makan': 'Food',
  'belanja': 'Shopping',
  'transportasi': 'Transport',
  'tagihan': 'Bills',
  'tagihan & utilitas': 'Bills & Utilities',
  'hiburan': 'Entertainment',
  'kesehatan': 'Health',
  'pendidikan': 'Education',
  'lainnya': 'Other',
  'gaji': 'Salary',
  'freelance': 'Freelance',
  'bonus': 'Bonus',
  'investasi': 'Investment',
  'hadiah': 'Gift',
  'transfer': 'Transfer',
  'tabungan': 'Savings',
  'cicilan': 'Installment',
  'rumah tangga': 'Household',
  'kopi': 'Coffee',
  'kopi & camilan': 'Coffee & Snacks',
  'kebutuhan pokok': 'Groceries',
  'perjalanan': 'Travel',
  'langganan': 'Subscription',
  'donasi': 'Donation',
  'bisnis': 'Business',
  'penjualan': 'Sales',
};
