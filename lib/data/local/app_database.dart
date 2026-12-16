import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'seed_data.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    Transactions,
    Budgets,
    SavingGoals,
    GoalDeposits,
    Installments,
    InstallmentPayments,
    AppNotifications,
    UserPreferences,
  ],
)
class ZetraxDatabase extends _$ZetraxDatabase {
  ZetraxDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'zetrax_db'));

  /// Creates an unseeded or custom-seeded database instance (ideal for unit tests).
  ZetraxDatabase.forTesting(super.executor, {this.seedDemoOnCreate = false});

  /// Production/Guest mode starts completely clean with built-in categories only.
  bool seedDemoOnCreate = false;

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      if (seedDemoOnCreate) {
        await SeedData.seedDemoRecords(this);
      } else {
        await SeedData.seedBuiltInCategories(this);
      }
    },
  );
}
