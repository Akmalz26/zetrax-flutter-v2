import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../local/app_database.dart';
import '../local/seed_data.dart';

@immutable
class BackupPreviewSummary {
  const BackupPreviewSummary({
    required this.exportedAt,
    required this.walletCount,
    required this.transactionCount,
    required this.budgetCount,
    required this.goalCount,
    required this.installmentCount,
  });

  final DateTime? exportedAt;
  final int walletCount;
  final int transactionCount;
  final int budgetCount;
  final int goalCount;
  final int installmentCount;
}

/// Full local application backup & restore service (versioned JSON format).
/// Exports & imports wallets, custom categories, transactions, budgets,
/// saving goals, goal deposits, installments, installment payments, and user preferences.
class AppBackupService {
  static const int currentSchemaVersion = 1;

  Future<String> buildBackupJson(ZetraxDatabase db) async {
    final wallets = await db.select(db.wallets).get();
    final customCategories = await (db.select(db.categories)
          ..where((c) => c.isBuiltIn.equals(false)))
        .get();
    final transactions = await db.select(db.transactions).get();
    final budgets = await db.select(db.budgets).get();
    final goals = await db.select(db.savingGoals).get();
    final deposits = await db.select(db.goalDeposits).get();
    final installments = await db.select(db.installments).get();
    final instPayments = await db.select(db.installmentPayments).get();
    final pref = await (db.select(db.userPreferences)
          ..where((p) => p.id.equals(1)))
        .getSingleOrNull();

    final payload = <String, dynamic>{
      'app': 'zetrax',
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'preferences': pref == null
          ? null
          : <String, dynamic>{
              'displayName': pref.displayName,
              'username': pref.username,
              'bio': pref.bio,
              'themeMode': pref.themeMode,
              'hideBalanceByDefault': pref.hideBalanceByDefault,
              'primaryCurrency': pref.primaryCurrency,
              'localeCode': pref.localeCode,
            },
      'customCategories': [
        for (final c in customCategories)
          <String, dynamic>{
            'id': c.id,
            'name': c.name,
            'type': c.type,
            'iconSymbol': c.iconSymbol,
            'colorValue': c.colorValue,
            'sortOrder': c.sortOrder,
          },
      ],
      'wallets': [
        for (final w in wallets)
          <String, dynamic>{
            'id': w.id,
            'name': w.name,
            'type': w.type,
            'iconSymbol': w.iconSymbol,
            'colorValue': w.colorValue,
            'initialBalance': w.initialBalance,
            'currentBalance': w.currentBalance,
            'currency': w.currency,
            'isDefault': w.isDefault,
            'isArchived': w.isArchived,
            'sortOrder': w.sortOrder,
          },
      ],
      'transactions': [
        for (final t in transactions)
          <String, dynamic>{
            'id': t.id,
            'type': t.type,
            'amount': t.amount,
            'walletId': t.walletId,
            'destinationWalletId': t.destinationWalletId,
            'adminFee': t.adminFee,
            'categoryId': t.categoryId,
            'title': t.title,
            'note': t.note,
            'occurredAt': t.occurredAt.toUtc().toIso8601String(),
            'source': t.source,
            'attachmentPath': t.attachmentPath,
          },
      ],
      'budgets': [
        for (final b in budgets)
          <String, dynamic>{
            'id': b.id,
            'categoryId': b.categoryId,
            'limitAmount': b.limitAmount,
            'period': b.period,
          },
      ],
      'savingGoals': [
        for (final g in goals)
          <String, dynamic>{
            'id': g.id,
            'name': g.name,
            'targetAmount': g.targetAmount,
            'currentAmount': g.currentAmount,
            'deadline': g.deadline?.toUtc().toIso8601String(),
            'iconSymbol': g.iconSymbol,
            'colorValue': g.colorValue,
            'sourceWalletId': g.sourceWalletId,
          },
      ],
      'goalDeposits': [
        for (final d in deposits)
          <String, dynamic>{
            'id': d.id,
            'goalId': d.goalId,
            'amount': d.amount,
            'walletId': d.walletId,
            'occurredAt': d.occurredAt.toUtc().toIso8601String(),
          },
      ],
      'installments': [
        for (final i in installments)
          <String, dynamic>{
            'id': i.id,
            'name': i.name,
            'totalAmount': i.totalAmount,
            'totalTenor': i.totalTenor,
            'paidTenor': i.paidTenor,
            'monthlyAmount': i.monthlyAmount,
            'dueDay': i.dueDay,
            'interestRate': i.interestRate,
            'walletId': i.walletId,
            'status': i.status,
          },
      ],
      'installmentPayments': [
        for (final p in instPayments)
          <String, dynamic>{
            'id': p.id,
            'installmentId': p.installmentId,
            'transactionId': p.transactionId,
            'paidAt': p.paidAt.toUtc().toIso8601String(),
          },
      ],
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<File> writeBackupFile(ZetraxDatabase db) async {
    final jsonText = await buildBackupJson(db);
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/zetrax_backup_$stamp.json');
    await file.writeAsString(jsonText);
    return file;
  }

  Future<File> exportAndShare(ZetraxDatabase db) async {
    final file = await writeBackupFile(db);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Cadangan Data Zetrax',
        text: 'File cadangan data aplikasi Zetrax (.json)',
      ),
    );
    return file;
  }

  BackupPreviewSummary inspectBackupJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'zetrax') {
      throw const FormatException(
        'File bukan cadangan resmi Zetrax yang valid.',
      );
    }

    List<dynamic> listOf(String key) =>
        (decoded[key] as List<dynamic>?) ?? const <dynamic>[];

    return BackupPreviewSummary(
      exportedAt: DateTime.tryParse('${decoded['exportedAt'] ?? ''}')?.toLocal(),
      walletCount: listOf('wallets').length,
      transactionCount: listOf('transactions').length,
      budgetCount: listOf('budgets').length,
      goalCount: listOf('savingGoals').length,
      installmentCount: listOf('installments').length,
    );
  }

  Future<BackupPreviewSummary> importBackupJson(
    ZetraxDatabase db,
    String rawJson,
  ) async {
    final summary = inspectBackupJson(rawJson);
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;

    List<Map<String, dynamic>> rows(String key) =>
        ((decoded[key] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    await db.transaction(() async {
      await db.delete(db.installmentPayments).go();
      await db.delete(db.goalDeposits).go();
      await db.delete(db.transactions).go();
      await db.delete(db.budgets).go();
      await db.delete(db.savingGoals).go();
      await db.delete(db.installments).go();
      await db.delete(db.wallets).go();
      await (db.delete(db.categories)..where((c) => c.isBuiltIn.equals(false)))
          .go();

      await SeedData.seedBuiltInCategories(db);

      final customCats = rows('customCategories');
      if (customCats.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.categories,
            customCats
                .map(
                  (c) => CategoriesCompanion.insert(
                    id: '${c['id']}',
                    name: '${c['name']}',
                    type: '${c['type']}',
                    iconSymbol: '${c['iconSymbol'] ?? 'tag'}',
                    colorValue: (c['colorValue'] as num?)?.toInt() ?? 0xFF136F46,
                    isBuiltIn: const Value(false),
                    sortOrder: Value((c['sortOrder'] as num?)?.toInt() ?? 50),
                  ),
                )
                .toList(),
          );
        });
      }

      final wallets = rows('wallets');
      if (wallets.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.wallets,
            wallets
                .map(
                  (w) => WalletsCompanion.insert(
                    id: '${w['id']}',
                    name: '${w['name']}',
                    type: '${w['type'] ?? 'cash'}',
                    iconSymbol: Value('${w['iconSymbol'] ?? 'wallet.pass'}'),
                    colorValue:
                        Value((w['colorValue'] as num?)?.toInt() ?? 0xFF136F46),
                    initialBalance:
                        Value((w['initialBalance'] as num?)?.toInt() ?? 0),
                    currentBalance:
                        Value((w['currentBalance'] as num?)?.toInt() ?? 0),
                    currency: Value('${w['currency'] ?? 'IDR'}'),
                    isDefault: Value((w['isDefault'] as bool?) ?? false),
                    isArchived: Value((w['isArchived'] as bool?) ?? false),
                    sortOrder: Value((w['sortOrder'] as num?)?.toInt() ?? 0),
                  ),
                )
                .toList(),
          );
        });
      }

      final txs = rows('transactions');
      if (txs.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.transactions,
            txs
                .map(
                  (t) => TransactionsCompanion.insert(
                    id: '${t['id']}',
                    type: '${t['type']}',
                    amount: (t['amount'] as num).toInt(),
                    walletId: '${t['walletId']}',
                    destinationWalletId:
                        Value(t['destinationWalletId'] as String?),
                    adminFee: Value((t['adminFee'] as num?)?.toInt() ?? 0),
                    categoryId: Value(t['categoryId'] as String?),
                    title: '${t['title']}',
                    note: Value('${t['note'] ?? ''}'),
                    occurredAt: DateTime.parse('${t['occurredAt']}').toLocal(),
                    source: Value('${t['source'] ?? 'manual'}'),
                    attachmentPath: Value(t['attachmentPath'] as String?),
                  ),
                )
                .toList(),
          );
        });
      }

      final budgets = rows('budgets');
      if (budgets.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.budgets,
            budgets
                .map(
                  (bg) => BudgetsCompanion.insert(
                    id: '${bg['id']}',
                    categoryId: '${bg['categoryId']}',
                    limitAmount: (bg['limitAmount'] as num).toInt(),
                    period: Value('${bg['period'] ?? 'monthly'}'),
                  ),
                )
                .toList(),
          );
        });
      }

      final goals = rows('savingGoals');
      if (goals.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.savingGoals,
            goals
                .map(
                  (g) => SavingGoalsCompanion.insert(
                    id: '${g['id']}',
                    name: '${g['name']}',
                    targetAmount: (g['targetAmount'] as num).toInt(),
                    currentAmount:
                        Value((g['currentAmount'] as num?)?.toInt() ?? 0),
                    deadline: Value(
                      g['deadline'] != null
                          ? DateTime.tryParse('${g['deadline']}')?.toLocal()
                          : null,
                    ),
                    iconSymbol: Value('${g['iconSymbol'] ?? 'shield.fill'}'),
                    colorValue:
                        Value((g['colorValue'] as num?)?.toInt() ?? 0xFF136F46),
                    sourceWalletId: Value(g['sourceWalletId'] as String?),
                  ),
                )
                .toList(),
          );
        });
      }

      final deposits = rows('goalDeposits');
      if (deposits.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.goalDeposits,
            deposits
                .map(
                  (d) => GoalDepositsCompanion.insert(
                    id: '${d['id']}',
                    goalId: '${d['goalId']}',
                    amount: (d['amount'] as num).toInt(),
                    walletId: Value(d['walletId'] as String?),
                    occurredAt: Value(
                      DateTime.tryParse('${d['occurredAt'] ?? ''}')?.toLocal() ??
                          DateTime.now(),
                    ),
                  ),
                )
                .toList(),
          );
        });
      }

      final installments = rows('installments');
      if (installments.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.installments,
            installments
                .map(
                  (i) => InstallmentsCompanion.insert(
                    id: '${i['id']}',
                    name: '${i['name']}',
                    totalAmount: (i['totalAmount'] as num).toInt(),
                    totalTenor: (i['totalTenor'] as num).toInt(),
                    paidTenor: Value((i['paidTenor'] as num?)?.toInt() ?? 0),
                    monthlyAmount: (i['monthlyAmount'] as num).toInt(),
                    dueDay: Value((i['dueDay'] as num?)?.toInt() ?? 5),
                    interestRate: Value(
                      (i['interestRate'] as num?)?.toDouble() ?? 0.0,
                    ),
                    walletId: Value(i['walletId'] as String?),
                    status: Value('${i['status'] ?? 'active'}'),
                  ),
                )
                .toList(),
          );
        });
      }

      final instPayments = rows('installmentPayments');
      if (instPayments.isNotEmpty) {
        await db.batch((b) {
          b.insertAllOnConflictUpdate(
            db.installmentPayments,
            instPayments
                .map(
                  (p) => InstallmentPaymentsCompanion.insert(
                    id: '${p['id']}',
                    installmentId: '${p['installmentId']}',
                    transactionId: Value(p['transactionId'] as String?),
                    paidAt: Value(
                      DateTime.tryParse('${p['paidAt'] ?? ''}')?.toLocal() ??
                          DateTime.now(),
                    ),
                  ),
                )
                .toList(),
          );
        });
      }

      final pref = decoded['preferences'];
      if (pref is Map<String, dynamic>) {
        await db.into(db.userPreferences).insertOnConflictUpdate(
              UserPreferencesCompanion(
                id: const Value(1),
                displayName: pref['displayName'] != null
                    ? Value('${pref['displayName']}')
                    : const Value.absent(),
                username: pref['username'] != null
                    ? Value('${pref['username']}')
                    : const Value.absent(),
                bio: pref['bio'] != null
                    ? Value('${pref['bio']}')
                    : const Value.absent(),
                themeMode: pref['themeMode'] != null
                    ? Value('${pref['themeMode']}')
                    : const Value.absent(),
                hideBalanceByDefault: pref['hideBalanceByDefault'] is bool
                    ? Value(pref['hideBalanceByDefault'] as bool)
                    : const Value.absent(),
                primaryCurrency: pref['primaryCurrency'] != null
                    ? Value('${pref['primaryCurrency']}')
                    : const Value.absent(),
                localeCode: pref['localeCode'] != null
                    ? Value('${pref['localeCode']}')
                    : const Value.absent(),
              ),
            );
      }
    });

    return summary;
  }
}
