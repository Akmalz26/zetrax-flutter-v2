import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../local/app_database.dart';

/// Bidirectional Offline-First Cloud Sync between local Drift SQLite and Supabase Postgres.
/// Respects RLS (`user_id = auth.uid()`) and scopes local demo IDs per user to prevent PK collisions.
///
/// Key safety guarantees:
/// - Every local write marks `_hasDirtyLocalChanges = true` (persisted across restarts).
/// - On pull-to-refresh (`syncOnLoginOrRefresh()`), pending local changes are ALWAYS pushed
///   to Supabase FIRST; remote pull only runs AFTER push succeeds so refresh NEVER wipes
///   or reverts newly recorded transactions, wallets, budgets, goals, or installments.
/// - Concurrent sync calls are serialized via `_activeSync` instead of being dropped.
class SupabaseSyncService {
  SupabaseSyncService(this._db);

  static const String _dirtyPrefKey = 'zetrax_sync_has_dirty_local_changes';

  final ZetraxDatabase _db;
  Timer? _debounceTimer;
  Future<void>? _activeSync;
  bool _hasDirtyLocalChanges = false;
  String? _lastError;

  bool get hasPendingLocalChanges => _hasDirtyLocalChanges;
  String? get lastError => _lastError;

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Scopes non-UUID demo slugs (`wallet_bca`, `tx_1`, etc.) per user so cloud PKs never collide.
  static String toRemoteId(String localId, String userId) {
    if (_uuidPattern.hasMatch(localId)) return localId;
    final prefix = '${userId.substring(0, 8)}_';
    if (localId.startsWith(prefix)) return localId;
    return '$prefix$localId';
  }

  static String toLocalId(String remoteId, String userId) {
    final prefix = '${userId.substring(0, 8)}_';
    if (remoteId.startsWith(prefix)) {
      return remoteId.substring(prefix.length);
    }
    return remoteId;
  }

  Future<bool> _readPersistedDirtyFlag() async {
    if (_hasDirtyLocalChanges) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final persisted = prefs.getBool(_dirtyPrefKey) ?? false;
      if (persisted) _hasDirtyLocalChanges = true;
      return persisted;
    } catch (_) {
      return _hasDirtyLocalChanges;
    }
  }

  Future<void> _setDirtyFlag(bool dirty) async {
    _hasDirtyLocalChanges = dirty;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_dirtyPrefKey, dirty);
    } catch (_) {}
  }

  /// Debounced background cloud push triggered after local repository mutations when logged in.
  void scheduleBackgroundPush() {
    if (SupabaseConfig.currentUser == null) return;
    _hasDirtyLocalChanges = true;
    unawaited(_setDirtyFlag(true));
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(pushAllToCloud());
    });
  }

  void dispose() {
    _debounceTimer?.cancel();
  }

  /// Serializes sync work so concurrent background push + pull-to-refresh never race.
  Future<void> _runSerialized(Future<void> Function() task) async {
    final previous = _activeSync;
    final completer = Completer<void>();
    _activeSync = completer.future;
    try {
      if (previous != null) {
        try {
          await previous;
        } catch (_) {}
      }
      await task();
    } finally {
      completer.complete();
      if (identical(_activeSync, completer.future)) {
        _activeSync = null;
      }
    }
  }

  /// Syncs profile & ledger when user logs in, registers, or pulls to refresh.
  ///
  /// - When [preferCloudOnLogin] is `true` (fresh login on a device), cloud data
  ///   populates local storage if the user already has cloud wallets.
  /// - When [preferCloudOnLogin] is `false` (pull-to-refresh during normal use),
  ///   any pending local changes are ALWAYS pushed to Supabase FIRST. Remote pull
  ///   only runs after push succeeds so local transactions & balances are never reverted.
  Future<void> syncOnLoginOrRefresh({bool preferCloudOnLogin = false}) async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;

    _debounceTimer?.cancel();

    await _runSerialized(() async {
      final uid = user.id;
      try {
        _lastError = null;
        final isDirty = await _readPersistedDirtyFlag();

        // On pull-to-refresh: ALWAYS push pending local mutations to Supabase first!
        if (!preferCloudOnLogin && isDirty) {
          await _pushLocalLedgerInternal(client, uid);
          await _setDirtyFlag(false);
        }

        // 1. Sync profile <-> local UserPreferences
        final remoteProfile = await client
            .from('profiles')
            .select()
            .eq('id', uid)
            .maybeSingle();

        if (remoteProfile != null) {
          await _db.into(_db.userPreferences).insertOnConflictUpdate(
                UserPreferencesCompanion(
                  id: const Value(1),
                  displayName: Value(
                    (remoteProfile['display_name'] as String?) ?? 'Pengguna',
                  ),
                  username: Value(
                    (remoteProfile['username'] as String?) ??
                        'user_${uid.substring(0, 6)}',
                  ),
                  bio: Value(
                    (remoteProfile['bio'] as String?) ??
                        'Mengatur uang dengan tenang',
                  ),
                  themeMode: Value(
                    (remoteProfile['theme_mode'] as String?) ?? 'system',
                  ),
                  hideBalanceByDefault: Value(
                    (remoteProfile['hide_balance_by_default'] as bool?) ??
                        false,
                  ),
                  primaryCurrency: Value(
                    (remoteProfile['primary_currency'] as String?) ?? 'IDR',
                  ),
                  localeCode: Value(
                    (remoteProfile['locale'] as String?) ?? 'id',
                  ),
                ),
              );
        }

        // 2. Check whether this user already has cloud wallets
        final remoteWallets = await client
            .from('wallets')
            .select()
            .eq('user_id', uid)
            .order('sort_order', ascending: true);

        if (remoteWallets.isNotEmpty) {
          // Only safe to pull because any dirty local changes were already pushed above!
          await _pullRemoteLedgerToLocal(client, uid, remoteWallets);
          await _setDirtyFlag(false);
        } else {
          await _pushLocalLedgerInternal(client, uid);
          await _setDirtyFlag(false);
        }
      } catch (e, st) {
        _lastError = e.toString();
        debugPrint('[ZetraxSync] syncOnLoginOrRefresh error: $e\n$st');
        // Offline-first: keep local data untouched and preserve dirty flag for next retry
      }
    });
  }

  Future<bool> pushAllToCloud() async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return false;

    _debounceTimer?.cancel();
    var ok = false;

    await _runSerialized(() async {
      try {
        _lastError = null;
        await _pushLocalLedgerInternal(client, user.id);
        await _setDirtyFlag(false);
        ok = true;
      } catch (e, st) {
        _lastError = e.toString();
        debugPrint('[ZetraxSync] pushAllToCloud error: $e\n$st');
        // Keep dirty flag true so the next push or pull-to-refresh retries!
        await _setDirtyFlag(true);
        ok = false;
      }
    });
    return ok;
  }

  Future<void> _pullRemoteLedgerToLocal(
    SupabaseClient client,
    String uid,
    List<Map<String, dynamic>> remoteWallets,
  ) async {
    final remoteCustomCats = await client
        .from('categories')
        .select()
        .eq('user_id', uid);
    final remoteTxs = await client
        .from('transactions')
        .select()
        .eq('user_id', uid)
        .order('occurred_at', ascending: false);
    final remoteBudgets = await client
        .from('budgets')
        .select()
        .eq('user_id', uid);
    final remoteGoals = await client
        .from('saving_goals')
        .select()
        .eq('user_id', uid);
    final remoteDeposits = await client
        .from('goal_deposits')
        .select()
        .eq('user_id', uid);
    final remoteInsts = await client
        .from('installments')
        .select()
        .eq('user_id', uid);
    final remotePayments = await client
        .from('installment_payments')
        .select()
        .eq('user_id', uid);
    final remoteNotifs = await client
        .from('notifications')
        .select()
        .eq('user_id', uid);

    await _db.transaction(() async {
      // Replace local ledger with authenticated user's cloud ledger
      await _db.delete(_db.installmentPayments).go();
      await _db.delete(_db.goalDeposits).go();
      await _db.delete(_db.transactions).go();
      await _db.delete(_db.budgets).go();
      await _db.delete(_db.savingGoals).go();
      await _db.delete(_db.installments).go();
      await _db.delete(_db.appNotifications).go();
      await _db.delete(_db.wallets).go();

      if (remoteCustomCats.isNotEmpty) {
        await _db.batch((b) {
          b.insertAllOnConflictUpdate(
            _db.categories,
            remoteCustomCats.map((raw) {
              final r = raw;
              return CategoriesCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                name: r['name'] as String,
                type: r['type'] as String,
                iconSymbol: r['icon_symbol'] as String,
                colorValue: (r['color_value'] as num).toInt(),
                isBuiltIn: const Value(false),
                sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 50),
              );
            }).toList(),
          );
        });
      }

      await _db.batch((b) {
        b.insertAllOnConflictUpdate(
          _db.wallets,
          remoteWallets.map((r) {
            return WalletsCompanion.insert(
              id: toLocalId(r['id'] as String, uid),
              name: r['name'] as String,
              type: r['type'] as String,
              iconSymbol: Value((r['icon_symbol'] as String?) ?? 'wallet.pass'),
              colorValue:
                  Value((r['color_value'] as num?)?.toInt() ?? 0xFF136F46),
              initialBalance:
                  Value((r['initial_balance'] as num?)?.toInt() ?? 0),
              currentBalance:
                  Value((r['current_balance'] as num?)?.toInt() ?? 0),
              currency: Value((r['currency'] as String?) ?? 'IDR'),
              isDefault: Value((r['is_default'] as bool?) ?? false),
              isArchived: Value((r['is_archived'] as bool?) ?? false),
              sortOrder: Value((r['sort_order'] as num?)?.toInt() ?? 0),
            );
          }).toList(),
        );

        if (remoteTxs.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.transactions,
            remoteTxs.map((raw) {
              final r = raw;
              final destId = r['destination_wallet_id'] as String?;
              final catId = r['category_id'] as String?;
              return TransactionsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                type: r['type'] as String,
                amount: (r['amount'] as num).toInt(),
                walletId: toLocalId(r['wallet_id'] as String, uid),
                destinationWalletId: Value(
                  destId != null ? toLocalId(destId, uid) : null,
                ),
                adminFee: Value((r['admin_fee'] as num?)?.toInt() ?? 0),
                categoryId: Value(
                  catId != null ? toLocalId(catId, uid) : null,
                ),
                title: r['title'] as String,
                note: Value((r['note'] as String?) ?? ''),
                occurredAt:
                    DateTime.parse(r['occurred_at'] as String).toLocal(),
                source: Value((r['source'] as String?) ?? 'manual'),
                attachmentPath: Value(r['attachment_url'] as String?),
              );
            }).toList(),
          );
        }

        if (remoteBudgets.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.budgets,
            remoteBudgets.map((raw) {
              final r = raw;
              return BudgetsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                categoryId: toLocalId(r['category_id'] as String, uid),
                limitAmount: (r['limit_amount'] as num).toInt(),
                period: Value((r['period'] as String?) ?? 'monthly'),
              );
            }).toList(),
          );
        }

        if (remoteGoals.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.savingGoals,
            remoteGoals.map((raw) {
              final r = raw;
              final srcWallet = r['source_wallet_id'] as String?;
              final dl = r['deadline'] as String?;
              return SavingGoalsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                name: r['name'] as String,
                targetAmount: (r['target_amount'] as num).toInt(),
                currentAmount:
                    Value((r['current_amount'] as num?)?.toInt() ?? 0),
                deadline:
                    Value(dl != null ? DateTime.parse(dl).toLocal() : null),
                iconSymbol:
                    Value((r['icon_symbol'] as String?) ?? 'shield.fill'),
                colorValue:
                    Value((r['color_value'] as num?)?.toInt() ?? 0xFF136F46),
                sourceWalletId: Value(
                  srcWallet != null ? toLocalId(srcWallet, uid) : null,
                ),
              );
            }).toList(),
          );
        }

        if (remoteDeposits.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.goalDeposits,
            remoteDeposits.map((raw) {
              final r = raw;
              final wId = r['wallet_id'] as String?;
              return GoalDepositsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                goalId: toLocalId(r['goal_id'] as String, uid),
                amount: (r['amount'] as num).toInt(),
                walletId: Value(wId != null ? toLocalId(wId, uid) : null),
                occurredAt: Value(
                  DateTime.parse(r['occurred_at'] as String).toLocal(),
                ),
              );
            }).toList(),
          );
        }

        if (remoteInsts.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.installments,
            remoteInsts.map((raw) {
              final r = raw;
              final wId = r['wallet_id'] as String?;
              return InstallmentsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                name: r['name'] as String,
                totalAmount: (r['total_amount'] as num).toInt(),
                totalTenor: (r['total_tenor'] as num).toInt(),
                paidTenor: Value((r['paid_tenor'] as num?)?.toInt() ?? 0),
                monthlyAmount: (r['monthly_amount'] as num).toInt(),
                dueDay: Value((r['due_day'] as num?)?.toInt() ?? 5),
                interestRate: Value(
                  (r['interest_rate'] as num?)?.toDouble() ?? 0.0,
                ),
                walletId: Value(wId != null ? toLocalId(wId, uid) : null),
                status: Value((r['status'] as String?) ?? 'active'),
              );
            }).toList(),
          );
        }

        if (remotePayments.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.installmentPayments,
            remotePayments.map((raw) {
              final r = raw;
              final txId = r['transaction_id'] as String?;
              return InstallmentPaymentsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                installmentId: toLocalId(r['installment_id'] as String, uid),
                transactionId:
                    Value(txId != null ? toLocalId(txId, uid) : null),
                paidAt: Value(DateTime.parse(r['paid_at'] as String).toLocal()),
              );
            }).toList(),
          );
        }

        if (remoteNotifs.isNotEmpty) {
          b.insertAllOnConflictUpdate(
            _db.appNotifications,
            remoteNotifs.map((raw) {
              final r = raw;
              return AppNotificationsCompanion.insert(
                id: toLocalId(r['id'] as String, uid),
                title: r['title'] as String,
                body: r['body'] as String,
                type: Value((r['type'] as String?) ?? 'system'),
                isRead: Value((r['is_read'] as bool?) ?? false),
                createdAt: Value(
                  DateTime.parse(r['created_at'] as String).toLocal(),
                ),
              );
            }).toList(),
          );
        }
      });
    });
  }

  Future<void> _pruneStaleCloudRows(
    SupabaseClient client,
    String table,
    String uid,
    Set<String> keepRemoteIds,
  ) async {
    final existing = await client.from(table).select('id').eq('user_id', uid);
    final staleIds = existing
        .map((r) => r['id'] as String)
        .where((rid) => !keepRemoteIds.contains(rid))
        .toList();
    if (staleIds.isNotEmpty) {
      await client
          .from(table)
          .delete()
          .eq('user_id', uid)
          .inFilter('id', staleIds);
    }
  }

  Future<void> _pushLocalLedgerInternal(
    SupabaseClient client,
    String uid,
  ) async {
    // 1. Profile preferences
    final pref = await (_db.select(_db.userPreferences)
          ..where((p) => p.id.equals(1)))
        .getSingleOrNull();
    if (pref != null) {
      await client.from('profiles').upsert({
        'id': uid,
        'display_name': pref.displayName,
        'bio': pref.bio,
        'theme_mode': pref.themeMode,
        'hide_balance_by_default': pref.hideBalanceByDefault,
        'primary_currency': pref.primaryCurrency,
        'locale': pref.localeCode,
        'onboarding_completed': true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }

    // 2. Custom categories
    final customCats = await (_db.select(_db.categories)
          ..where((c) => c.isBuiltIn.equals(false)))
        .get();
    if (customCats.isNotEmpty) {
      await client.from('categories').upsert(
            customCats
                .map((c) => {
                      'id': toRemoteId(c.id, uid),
                      'user_id': uid,
                      'name': c.name,
                      'type': c.type,
                      'icon_symbol': c.iconSymbol,
                      'color_value': c.colorValue,
                      'is_built_in': false,
                      'sort_order': c.sortOrder,
                    })
                .toList(),
          );
    }

    final builtInIds = {
      for (final c in await (_db.select(_db.categories)
            ..where((c) => c.isBuiltIn.equals(true)))
          .get())
        c.id,
    };
    String? mapCatId(String? id) {
      if (id == null) return null;
      return builtInIds.contains(id) ? id : toRemoteId(id, uid);
    }

    // 3. Wallets (upsert FIRST before child tables, then prune stale wallets)
    final localWallets = await _db.select(_db.wallets).get();
    final remoteWalletIds =
        localWallets.map((w) => toRemoteId(w.id, uid)).toSet();
    if (localWallets.isNotEmpty) {
      await client.from('wallets').upsert(
            localWallets
                .map((w) => {
                      'id': toRemoteId(w.id, uid),
                      'user_id': uid,
                      'name': w.name,
                      'type': w.type,
                      'icon_symbol': w.iconSymbol,
                      'color_value': w.colorValue,
                      'initial_balance': w.initialBalance,
                      'current_balance': w.currentBalance,
                      'currency': w.currency,
                      'is_default': w.isDefault,
                      'is_archived': w.isArchived,
                      'sort_order': w.sortOrder,
                      'updated_at': w.updatedAt.toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(client, 'wallets', uid, remoteWalletIds);

    // 4. Transactions (upsert + prune deleted cloud transactions)
    final localTxs = await _db.select(_db.transactions).get();
    final validTxs = localTxs
        .where((t) => remoteWalletIds.contains(toRemoteId(t.walletId, uid)))
        .toList();
    final remoteTxIds = validTxs.map((t) => toRemoteId(t.id, uid)).toSet();
    if (validTxs.isNotEmpty) {
      await client.from('transactions').upsert(
            validTxs
                .map((t) => {
                      'id': toRemoteId(t.id, uid),
                      'user_id': uid,
                      'type': t.type,
                      'amount': t.amount,
                      'wallet_id': toRemoteId(t.walletId, uid),
                      'destination_wallet_id': t.destinationWalletId != null &&
                              remoteWalletIds.contains(
                                toRemoteId(t.destinationWalletId!, uid),
                              )
                          ? toRemoteId(t.destinationWalletId!, uid)
                          : null,
                      'admin_fee': t.adminFee,
                      'category_id': mapCatId(t.categoryId),
                      'title': t.title,
                      'note': t.note,
                      'occurred_at': t.occurredAt.toUtc().toIso8601String(),
                      'source': t.source,
                      'attachment_url': t.attachmentPath,
                      'updated_at': t.updatedAt.toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(client, 'transactions', uid, remoteTxIds);

    // 5. Budgets (upsert + prune deleted)
    final localBudgets = await _db.select(_db.budgets).get();
    final remoteBudgetIds =
        localBudgets.map((b) => toRemoteId(b.id, uid)).toSet();
    await _pruneStaleCloudRows(client, 'budgets', uid, remoteBudgetIds);
    if (localBudgets.isNotEmpty) {
      await client.from('budgets').upsert(
            localBudgets
                .map((b) => {
                      'id': toRemoteId(b.id, uid),
                      'user_id': uid,
                      'category_id': mapCatId(b.categoryId) ?? b.categoryId,
                      'limit_amount': b.limitAmount,
                      'period': b.period,
                      'updated_at': b.updatedAt.toUtc().toIso8601String(),
                    })
                .toList(),
            onConflict: 'user_id,category_id,period',
          );
    }

    // 6. Saving Goals + Goal Deposits (upsert + prune deleted)
    final localGoals = await _db.select(_db.savingGoals).get();
    final remoteGoalIds = localGoals.map((g) => toRemoteId(g.id, uid)).toSet();
    if (localGoals.isNotEmpty) {
      await client.from('saving_goals').upsert(
            localGoals
                .map((g) => {
                      'id': toRemoteId(g.id, uid),
                      'user_id': uid,
                      'name': g.name,
                      'target_amount': g.targetAmount,
                      'current_amount': g.currentAmount,
                      'deadline': g.deadline?.toUtc().toIso8601String(),
                      'icon_symbol': g.iconSymbol,
                      'color_value': g.colorValue,
                      'source_wallet_id': g.sourceWalletId != null &&
                              remoteWalletIds.contains(
                                toRemoteId(g.sourceWalletId!, uid),
                              )
                          ? toRemoteId(g.sourceWalletId!, uid)
                          : null,
                      'updated_at': DateTime.now().toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(client, 'saving_goals', uid, remoteGoalIds);

    final localDeposits = await _db.select(_db.goalDeposits).get();
    final validDeposits = localDeposits
        .where((d) => remoteGoalIds.contains(toRemoteId(d.goalId, uid)))
        .toList();
    final remoteDepositIds =
        validDeposits.map((d) => toRemoteId(d.id, uid)).toSet();
    if (validDeposits.isNotEmpty) {
      await client.from('goal_deposits').upsert(
            validDeposits
                .map((d) => {
                      'id': toRemoteId(d.id, uid),
                      'user_id': uid,
                      'goal_id': toRemoteId(d.goalId, uid),
                      'amount': d.amount,
                      'wallet_id': d.walletId != null &&
                              remoteWalletIds.contains(
                                toRemoteId(d.walletId!, uid),
                              )
                          ? toRemoteId(d.walletId!, uid)
                          : null,
                      'occurred_at': d.occurredAt.toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(client, 'goal_deposits', uid, remoteDepositIds);

    // 7. Installments + Installment Payments (upsert + prune deleted)
    final localInsts = await _db.select(_db.installments).get();
    final remoteInstIds = localInsts.map((i) => toRemoteId(i.id, uid)).toSet();
    if (localInsts.isNotEmpty) {
      await client.from('installments').upsert(
            localInsts
                .map((i) => {
                      'id': toRemoteId(i.id, uid),
                      'user_id': uid,
                      'name': i.name,
                      'total_amount': i.totalAmount,
                      'total_tenor': i.totalTenor,
                      'paid_tenor': i.paidTenor,
                      'monthly_amount': i.monthlyAmount,
                      'due_day': i.dueDay,
                      'interest_rate': i.interestRate,
                      'wallet_id': i.walletId != null &&
                              remoteWalletIds.contains(
                                toRemoteId(i.walletId!, uid),
                              )
                          ? toRemoteId(i.walletId!, uid)
                          : null,
                      'status': i.status,
                      'updated_at': DateTime.now().toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(client, 'installments', uid, remoteInstIds);

    final localPayments = await _db.select(_db.installmentPayments).get();
    final validPayments = localPayments
        .where((p) => remoteInstIds.contains(toRemoteId(p.installmentId, uid)))
        .toList();
    final remotePaymentIds =
        validPayments.map((p) => toRemoteId(p.id, uid)).toSet();
    if (validPayments.isNotEmpty) {
      await client.from('installment_payments').upsert(
            validPayments
                .map((p) => {
                      'id': toRemoteId(p.id, uid),
                      'user_id': uid,
                      'installment_id': toRemoteId(p.installmentId, uid),
                      'transaction_id': p.transactionId != null &&
                              remoteTxIds.contains(
                                toRemoteId(p.transactionId!, uid),
                              )
                          ? toRemoteId(p.transactionId!, uid)
                          : null,
                      'paid_at': p.paidAt.toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
    await _pruneStaleCloudRows(
      client,
      'installment_payments',
      uid,
      remotePaymentIds,
    );

    // 8. Notifications
    final localNotifs = await _db.select(_db.appNotifications).get();
    if (localNotifs.isNotEmpty) {
      await client.from('notifications').upsert(
            localNotifs
                .map((n) => {
                      'id': toRemoteId(n.id, uid),
                      'user_id': uid,
                      'title': n.title,
                      'body': n.body,
                      'type': n.type,
                      'is_read': n.isRead,
                      'created_at': n.createdAt.toUtc().toIso8601String(),
                    })
                .toList(),
          );
    }
  }

  /// Permanently deletes the signed-in user's Supabase account via Edge Function
  /// (`PRD.md` §6.2 App Store compliance) and clears local records.
  Future<void> deleteMyCloudAccount() async {
    final client = SupabaseConfig.clientOrNull;
    final session = client?.auth.currentSession;
    if (client == null || session == null) {
      throw Exception('Tidak ada sesi akun cloud yang aktif.');
    }

    final response = await http.post(
      Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
      headers: {
        'Content-Type': 'application/json',
        'apikey': SupabaseConfig.publishableKey,
        'Authorization': 'Bearer ${session.accessToken}',
      },
      body: jsonEncode({'mode': 'delete_account'}),
    );

    if (response.statusCode >= 300) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(body['error'] ?? 'Gagal menghapus akun.');
    }

    await client.auth.signOut();
  }
}
