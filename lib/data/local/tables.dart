import 'package:drift/drift.dart';

/// Wallets table (`wallets` in PRD §8).
/// All monetary values are stored as integer Rupiah units to prevent floating-point drift.
class Wallets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// `cash` | `bank` | `ewallet` | `creditCard` | `other`
  TextColumn get type => text()();
  TextColumn get iconSymbol => text().withDefault(const Constant('wallet.pass'))();
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF136F46))();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  IntColumn get currentBalance => integer().withDefault(const Constant(0))();
  TextColumn get currency => text().withDefault(const Constant('IDR'))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Transaction categories (`categories` in PRD §8).
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// `income` | `expense`
  TextColumn get type => text()();
  TextColumn get iconSymbol => text()();
  IntColumn get colorValue => integer()();
  BoolColumn get isBuiltIn => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Core financial transactions (`transactions` in PRD §8).
class Transactions extends Table {
  TextColumn get id => text()();

  /// `income` | `expense` | `transfer`
  TextColumn get type => text()();

  /// Positive integer amount in IDR
  IntColumn get amount => integer()();
  @ReferenceName('sourceTransactions')
  TextColumn get walletId => text().references(Wallets, #id)();
  @ReferenceName('destinationTransactions')
  TextColumn get destinationWalletId =>
      text().nullable().references(Wallets, #id)();
  IntColumn get adminFee => integer().withDefault(const Constant(0))();
  TextColumn get categoryId =>
      text().nullable().references(Categories, #id)();

  /// Primary display label (e.g., `Makan siang`, `Gaji Desember`)
  TextColumn get title => text()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get occurredAt => dateTime()();

  /// `manual` | `voice` | `scan`
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get attachmentPath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Monthly category budgets (`budgets` in PRD §8).
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  IntColumn get limitAmount => integer()();
  TextColumn get period => text().withDefault(const Constant('monthly'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Saving goals (`saving_goals` in PRD §8).
class SavingGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()();
  IntColumn get currentAmount => integer().withDefault(const Constant(0))();
  DateTimeColumn get deadline => dateTime().nullable()();
  TextColumn get iconSymbol => text().withDefault(const Constant('shield.fill'))();
  IntColumn get colorValue => integer().withDefault(const Constant(0xFF136F46))();
  TextColumn get sourceWalletId => text().nullable().references(Wallets, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Goal deposit/withdrawal ledger (`goal_deposits` in PRD §8).
class GoalDeposits extends Table {
  TextColumn get id => text()();
  TextColumn get goalId => text().references(SavingGoals, #id)();
  IntColumn get amount => integer()();
  TextColumn get walletId => text().nullable().references(Wallets, #id)();
  DateTimeColumn get occurredAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Installments (`installments` in PRD §8).
class Installments extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get totalAmount => integer()();
  IntColumn get totalTenor => integer()();
  IntColumn get paidTenor => integer().withDefault(const Constant(0))();
  IntColumn get monthlyAmount => integer()();

  /// Day of month (1..31) when payment is due
  IntColumn get dueDay => integer().withDefault(const Constant(5))();
  RealColumn get interestRate => real().withDefault(const Constant(0))();
  TextColumn get walletId => text().nullable().references(Wallets, #id)();

  /// `active` | `due` | `overdue` | `paidOff`
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Installment payment records (`installment_payments` in PRD §8).
class InstallmentPayments extends Table {
  TextColumn get id => text()();
  TextColumn get installmentId => text().references(Installments, #id)();
  TextColumn get transactionId => text().nullable().references(Transactions, #id)();
  DateTimeColumn get paidAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// In-app notifications (`notifications` in PRD §8).
class AppNotifications extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();

  /// `installment` | `goal` | `budget` | `system`
  TextColumn get type => text().withDefault(const Constant('system'))();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local user preferences & profile customization (`profiles` / `settings`).
class UserPreferences extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get displayName => text().withDefault(const Constant('Al'))();
  TextColumn get username => text().withDefault(const Constant('al_zetrax'))();
  TextColumn get bio =>
      text().withDefault(const Constant('Mengatur uang dengan tenang'))();

  /// `system` | `light` | `dark`
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  BoolColumn get hideBalanceByDefault =>
      boolean().withDefault(const Constant(false))();
  TextColumn get primaryCurrency => text().withDefault(const Constant('IDR'))();
  TextColumn get localeCode => text().withDefault(const Constant('id'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
