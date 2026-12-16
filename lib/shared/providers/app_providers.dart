import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_color_palettes.dart';
import '../../core/utils/biometric_auth_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/local/app_database.dart';
import '../../data/models/finance_models.dart';
import '../../data/remote/app_backup_service.dart';
import '../../data/remote/frankfurter_currency_service.dart';
import '../../data/remote/login_audit_service.dart';
import '../../data/remote/password_reset_gateway.dart';
import '../../data/remote/supabase_sync_service.dart';
import '../../data/remote/zetrax_ai_service.dart';
import '../../data/repositories/finance_repository.dart';

/// Controls whether `/splash` runs at cold start (`true` in `main.dart`, `false` in isolated widget tests).
final enableBootSplashProvider = Provider<bool>((ref) => false);

/// Controls whether `SplashScreen` initializes the live Supabase SDK (`true` in `main.dart`).
final initializeSupabaseInSplashProvider = Provider<bool>((ref) => false);

/// Singleton Drift database provider (overridable in tests with in-memory executor).
final zetraxDatabaseProvider = Provider<ZetraxDatabase>((ref) {
  final db = ZetraxDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Bidirectional Supabase cloud sync service.
final supabaseSyncServiceProvider = Provider<SupabaseSyncService>((ref) {
  final db = ref.watch(zetraxDatabaseProvider);
  final service = SupabaseSyncService(db);
  ref.onDispose(service.dispose);
  return service;
});

/// Edge Function AI service (Gemini Rolling Pool).
final zetraxAiServiceProvider = Provider<ZetraxAiService>((ref) {
  return ZetraxAiService();
});

/// Gateway for the 6-digit OTP password reset flow (overridable in tests).
final passwordResetGatewayProvider = Provider<PasswordResetGateway>((ref) {
  return SupabasePasswordResetGateway();
});

/// Progressive resend cooldown tracker for OTP password reset.
final otpResendCooldownProvider = Provider<OtpResendCooldownManager>((ref) {
  return OtpResendCooldownManager();
});

/// Hardware biometric authentication service (Face ID / Fingerprint).
final biometricAuthServiceProvider = Provider<BiometricAuthService>((ref) {
  return BiometricAuthService();
});

/// Device login audit trail service (Supabase `login_audit_logs` + local cache).
final loginAuditServiceProvider = Provider<LoginAuditService>((ref) {
  return LoginAuditService();
});

/// Full application JSON export & import backup service.
final appBackupServiceProvider = Provider<AppBackupService>((ref) {
  return AppBackupService();
});

/// Live Frankfurter API (ECB) exchange rate & historical trend service.
final frankfurterCurrencyServiceProvider = Provider<FrankfurterCurrencyService>(
  (ref) => FrankfurterCurrencyService(),
);

/// Cached + live IDR-base exchange rates snapshot from Frankfurter API.
class ExchangeRatesNotifier extends Notifier<ExchangeRatesSnapshot> {
  @override
  ExchangeRatesSnapshot build() {
    _hydrateAndRefresh();
    return FrankfurterCurrencyService.fallbackIdrSnapshot;
  }

  Future<void> _hydrateAndRefresh() async {
    final service = ref.read(frankfurterCurrencyServiceProvider);
    final cached = await service.readCachedRates(base: 'IDR');
    if (cached != null) {
      state = cached;
    }
    // Only hit live network in real runtime (not isolated tests unless explicitly refreshed)
    if (!SupabaseConfig.isInitialized) return;
    final live = await service.fetchLatestRates(base: 'IDR');
    state = live;
  }

  Future<ExchangeRatesSnapshot> refresh({bool force = true}) async {
    final service = ref.read(frankfurterCurrencyServiceProvider);
    final live = await service.fetchLatestRates(
      base: 'IDR',
      forceRefresh: force,
    );
    state = live;
    return live;
  }
}

final exchangeRatesProvider =
    NotifierProvider<ExchangeRatesNotifier, ExchangeRatesSnapshot>(
      ExchangeRatesNotifier.new,
    );

/// Live Supabase Auth session stream (emits `null` when offline or signed out).
final authSessionProvider = StreamProvider<Session?>((ref) async* {
  final client = SupabaseConfig.clientOrNull;
  if (client == null) {
    yield null;
    return;
  }
  yield client.auth.currentSession;
  await for (final authState in client.auth.onAuthStateChange) {
    yield authState.session;
  }
});

/// Whether the app is currently running in unauthenticated Guest trial mode.
/// In production (`SupabaseConfig.isInitialized == true`), any user without a
/// live session is treated as Guest. Overridable directly in widget tests.
final isGuestModeProvider = Provider<bool>((ref) {
  final session = ref.watch(authSessionProvider).asData?.value;
  if (session != null) return false;
  return SupabaseConfig.isInitialized;
});

/// Domain finance repository provider.
final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(zetraxDatabaseProvider);
  final sync = ref.watch(supabaseSyncServiceProvider);
  return DriftFinanceRepository(db, syncService: sync);
});

/// Reactive user preferences (displayName, themeMode, hideBalanceByDefault, etc.).
final userPreferencesProvider = StreamProvider<UserPreference>((ref) {
  return ref.watch(financeRepositoryProvider).watchUserPreferences();
});

/// Derived Flutter [ThemeMode] from persisted user preference.
final appThemeModeProvider = Provider<ThemeMode>((ref) {
  final pref = ref.watch(userPreferencesProvider).asData?.value;
  switch (pref?.themeMode) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
});

/// Derived active locale code (`id` or `en`).
final appLocaleCodeProvider = Provider<String>((ref) {
  final code = ref.watch(userPreferencesProvider).asData?.value.localeCode;
  return code == 'en' ? 'en' : 'id';
});

/// Derived active currency code (`IDR`, `USD`, `SGD`, `MYR`, `EUR`, `JPY`, `GBP`, `AUD`).
final appCurrencyCodeProvider = Provider<String>((ref) {
  return ref.watch(userPreferencesProvider).asData?.value.primaryCurrency ??
      'IDR';
});

/// Persisted notification preference switches for Zetrax.
@immutable
class NotificationPreferencesState {
  const NotificationPreferencesState({
    this.installmentDueReminder = true,
    this.installmentDaysBefore = 3,
    this.budgetLimitAlerts = true,
    this.savingGoalUpdates = true,
    this.dailyRecordReminder = false,
    this.dailyReminderHour = 20,
    this.weeklySummaryDigest = true,
    this.securityLoginAlerts = true,
  });

  final bool installmentDueReminder;
  final int installmentDaysBefore;
  final bool budgetLimitAlerts;
  final bool savingGoalUpdates;
  final bool dailyRecordReminder;
  final int dailyReminderHour;
  final bool weeklySummaryDigest;
  final bool securityLoginAlerts;

  NotificationPreferencesState copyWith({
    bool? installmentDueReminder,
    int? installmentDaysBefore,
    bool? budgetLimitAlerts,
    bool? savingGoalUpdates,
    bool? dailyRecordReminder,
    int? dailyReminderHour,
    bool? weeklySummaryDigest,
    bool? securityLoginAlerts,
  }) {
    return NotificationPreferencesState(
      installmentDueReminder:
          installmentDueReminder ?? this.installmentDueReminder,
      installmentDaysBefore:
          installmentDaysBefore ?? this.installmentDaysBefore,
      budgetLimitAlerts: budgetLimitAlerts ?? this.budgetLimitAlerts,
      savingGoalUpdates: savingGoalUpdates ?? this.savingGoalUpdates,
      dailyRecordReminder: dailyRecordReminder ?? this.dailyRecordReminder,
      dailyReminderHour: dailyReminderHour ?? this.dailyReminderHour,
      weeklySummaryDigest: weeklySummaryDigest ?? this.weeklySummaryDigest,
      securityLoginAlerts: securityLoginAlerts ?? this.securityLoginAlerts,
    );
  }
}

class NotificationSettingsNotifier extends Notifier<NotificationPreferencesState> {
  static const _kInstallment = 'zetrax_notif_installment';
  static const _kInstallmentDays = 'zetrax_notif_installment_days';
  static const _kBudget = 'zetrax_notif_budget';
  static const _kGoal = 'zetrax_notif_goal';
  static const _kDaily = 'zetrax_notif_daily';
  static const _kDailyHour = 'zetrax_notif_daily_hour';
  static const _kWeekly = 'zetrax_notif_weekly';
  static const _kSecurity = 'zetrax_notif_security';

  @override
  NotificationPreferencesState build() {
    _hydrate();
    return const NotificationPreferencesState();
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = NotificationPreferencesState(
        installmentDueReminder: prefs.getBool(_kInstallment) ?? true,
        installmentDaysBefore: prefs.getInt(_kInstallmentDays) ?? 3,
        budgetLimitAlerts: prefs.getBool(_kBudget) ?? true,
        savingGoalUpdates: prefs.getBool(_kGoal) ?? true,
        dailyRecordReminder: prefs.getBool(_kDaily) ?? false,
        dailyReminderHour: prefs.getInt(_kDailyHour) ?? 20,
        weeklySummaryDigest: prefs.getBool(_kWeekly) ?? true,
        securityLoginAlerts: prefs.getBool(_kSecurity) ?? true,
      );
    } catch (_) {}
  }

  Future<void> update(NotificationPreferencesState next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kInstallment, next.installmentDueReminder);
      await prefs.setInt(_kInstallmentDays, next.installmentDaysBefore);
      await prefs.setBool(_kBudget, next.budgetLimitAlerts);
      await prefs.setBool(_kGoal, next.savingGoalUpdates);
      await prefs.setBool(_kDaily, next.dailyRecordReminder);
      await prefs.setInt(_kDailyHour, next.dailyReminderHour);
      await prefs.setBool(_kWeekly, next.weeklySummaryDigest);
      await prefs.setBool(_kSecurity, next.securityLoginAlerts);
    } catch (_) {}
  }
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsNotifier, NotificationPreferencesState>(
      NotificationSettingsNotifier.new,
    );

/// Reactive full-app color palette ID (`emerald`, `teal`, `ocean`, `sky`, `indigo`,
/// `violet`, `fuchsia`, `rose`, `coral`, `amber`, `olive`, `slate`).
class AppColorPaletteNotifier extends Notifier<String> {
  @override
  String build() {
    _hydrateFromStorage();
    return ZetraxPalettes.defaultId;
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(ZetraxPalettes.storageKey);
      if (saved != null && saved != state) {
        state = ZetraxPalettes.byId(saved).id;
      }
    } catch (_) {}
  }

  Future<void> selectPalette(String paletteId) async {
    final valid = ZetraxPalettes.byId(paletteId);
    state = valid.id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(ZetraxPalettes.storageKey, valid.id);

      final client = SupabaseConfig.clientOrNull;
      final uid = client?.auth.currentUser?.id;
      if (client != null && uid != null) {
        unawaited(
          client.from('profiles').update({
            'accent_color': valid.lightBrand.toARGB32(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', uid),
        );
      }
    } catch (_) {}
  }
}

final appColorPaletteIdProvider =
    NotifierProvider<AppColorPaletteNotifier, String>(
      AppColorPaletteNotifier.new,
    );

final activeColorPaletteProvider = Provider<ZetraxColorPalette>((ref) {
  final id = ref.watch(appColorPaletteIdProvider);
  return ZetraxPalettes.byId(id);
});

/// Controls whether native iOS 26 UITabBar should hide while a modal sheet is open
/// so PlatformViews (`UiKitView`) never bleed through Flutter bottom sheets.
class ModalSheetCountNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void pushSheet() => state = state + 1;
  void popSheet() => state = state > 0 ? state - 1 : 0;
}

final modalSheetCountProvider =
    NotifierProvider<ModalSheetCountNotifier, int>(ModalSheetCountNotifier.new);

final isModalSheetOpenProvider = Provider<bool>((ref) {
  return ref.watch(modalSheetCountProvider) > 0;
});

/// Tracks temporary balance visibility toggle on Dashboard (`eye` / `eye.slash`).
class BalanceMaskOverrideNotifier extends Notifier<bool?> {
  @override
  bool? build() => null;

  void toggle(bool currentEffective) => state = !currentEffective;
}

final balanceMaskOverrideProvider =
    NotifierProvider<BalanceMaskOverrideNotifier, bool?>(
      BalanceMaskOverrideNotifier.new,
    );

final isBalanceHiddenProvider = Provider<bool>((ref) {
  final override = ref.watch(balanceMaskOverrideProvider);
  if (override != null) return override;
  return ref.watch(userPreferencesProvider).asData?.value.hideBalanceByDefault ??
      false;
});

/// Dashboard summary period (`Minggu` vs `Bulan`).
class SummaryPeriodNotifier extends Notifier<SummaryPeriod> {
  @override
  SummaryPeriod build() => SummaryPeriod.month;

  void select(SummaryPeriod period) => state = period;
}

final summaryPeriodProvider =
    NotifierProvider<SummaryPeriodNotifier, SummaryPeriod>(
      SummaryPeriodNotifier.new,
    );

/// Live dashboard snapshot stream keyed to the active [SummaryPeriod] & locale.
final dashboardSnapshotProvider = StreamProvider<DashboardSnapshot>((ref) {
  final period = ref.watch(summaryPeriodProvider);
  final locale = ref.watch(appLocaleCodeProvider);
  DateFormatter.setActiveLocale(locale);
  return ref.watch(financeRepositoryProvider).watchDashboardSnapshot(period);
});

/// Active transaction list filter state.
class TransactionFilterNotifier extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => const TransactionFilter();

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setQuickType(QuickTransactionFilter type) {
    state = state.copyWith(quickType: type);
  }

  void applyFilter(TransactionFilter newFilter) {
    state = newFilter.copyWith(searchQuery: state.searchQuery);
  }

  void resetAll() {
    state = const TransactionFilter();
  }
}

final transactionFilterProvider =
    NotifierProvider<TransactionFilterNotifier, TransactionFilter>(
      TransactionFilterNotifier.new,
    );

/// Filtered & day-grouped transactions stream.
final filteredTransactionsProvider = StreamProvider<TransactionsListViewData>((
  ref,
) {
  final filter = ref.watch(transactionFilterProvider);
  final locale = ref.watch(appLocaleCodeProvider);
  DateFormatter.setActiveLocale(locale);
  return ref.watch(financeRepositoryProvider).watchFilteredTransactions(filter);
});

/// Single transaction detail stream.
final transactionDetailProvider =
    StreamProvider.family<EnrichedTransaction?, String>((ref, id) {
      return ref.watch(financeRepositoryProvider).watchTransactionById(id);
    });

/// Active wallets list.
final walletsProvider = StreamProvider<List<Wallet>>((ref) {
  return ref.watch(financeRepositoryProvider).watchWallets();
});

/// All wallets including archived.
final allWalletsProvider = StreamProvider<List<Wallet>>((ref) {
  return ref
      .watch(financeRepositoryProvider)
      .watchWallets(includeArchived: true);
});

/// Categories by type (`income` or `expense`, or `null` for all).
final categoriesByTypeProvider =
    StreamProvider.family<List<Category>, String?>((ref, type) {
      return ref.watch(financeRepositoryProvider).watchCategories(type: type);
    });

/// Monthly category budget progress stream.
final budgetProgressProvider = StreamProvider<List<BudgetProgressItem>>((ref) {
  return ref.watch(financeRepositoryProvider).watchBudgetProgress();
});

/// Saving goals stream.
final savingGoalsProvider = StreamProvider<List<SavingGoal>>((ref) {
  return ref.watch(financeRepositoryProvider).watchSavingGoals();
});

/// Installments stream.
final installmentsProvider = StreamProvider<List<Installment>>((ref) {
  return ref.watch(financeRepositoryProvider).watchInstallments();
});

/// Notifications & unread count streams.
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  return ref.watch(financeRepositoryProvider).watchNotifications();
});

final unreadNotificationCountProvider = StreamProvider<int>((ref) {
  return ref.watch(financeRepositoryProvider).watchUnreadNotificationCount();
});
