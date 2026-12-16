import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai/presentation/ai_assistant_screen.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/onboarding_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/budgets/presentation/budget_detail_screens.dart';
import '../features/budgets/presentation/budgets_screen.dart';
import '../features/currency/presentation/currency_converter_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/reports/presentation/export_report_screen.dart';
import '../features/settings/presentation/appearance_screen.dart';
import '../features/settings/presentation/data_transfer_screen.dart';
import '../features/settings/presentation/info_legal_screens.dart';
import '../features/settings/presentation/login_audit_trail_screen.dart';
import '../features/settings/presentation/notification_settings_screen.dart';
import '../features/settings/presentation/profile_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/transactions/presentation/transaction_detail_screen.dart';
import '../features/transactions/presentation/transactions_screen.dart';
import '../features/wallets/presentation/wallets_screen.dart';
import '../shared/providers/app_providers.dart';
import '../shared/widgets/interactive_motion.dart';
import '../shared/widgets/zetrax_shell_scaffold.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  final enableSplash = ref.watch(enableBootSplashProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: enableSplash ? '/splash' : '/home',
    routes: [
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/splash',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          isFadeScale: true,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/onboarding',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          isFadeScale: true,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/login',
        pageBuilder: (context, state) {
          final isReg = state.uri.queryParameters['mode'] == 'register';
          return buildInteractivePage(
            state: state,
            isFadeScale: true,
            child: AuthScreen(initialRegister: isReg),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/forgot-password',
        pageBuilder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return buildInteractivePage(
            state: state,
            child: ForgotPasswordScreen(initialEmail: email),
          );
        },
      ),
      StatefulShellRoute(
        builder: (context, state, navigationShell) {
          return ZetraxShellScaffold(navigationShell: navigationShell);
        },
        navigatorContainerBuilder: (context, navigationShell, children) {
          return AnimatedBranchContainer(
            currentIndex: navigationShell.currentIndex,
            children: children,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (context, state) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/budgets',
                builder: (context, state) => const BudgetsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallets',
                builder: (context, state) => const WalletsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/budgets/budget/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return buildInteractivePage(
            state: state,
            child: BudgetDetailScreen(budgetId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/budgets/goal/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return buildInteractivePage(
            state: state,
            child: SavingGoalDetailScreen(goalId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/budgets/installment/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return buildInteractivePage(
            state: state,
            child: InstallmentDetailScreen(installmentId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/transactions/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return buildInteractivePage(
            state: state,
            child: TransactionDetailScreen(transactionId: id),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/ai-assistant',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const AiAssistantScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/currency-converter',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const CurrencyConverterScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/reports',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const ExportReportScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/notifications',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/profile',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const ProfileScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/appearance',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const AppearanceScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/notifications',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const NotificationSettingsScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/audit-trail',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const LoginAuditTrailScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/data-transfer',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const DataTransferScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/help',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const HelpCenterScreen(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/privacy',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const LegalDocumentScreen(isPrivacyPolicy: true),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/terms',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const LegalDocumentScreen(isPrivacyPolicy: false),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/about',
        pageBuilder: (context, state) => buildInteractivePage(
          state: state,
          child: const AboutZetraxScreen(),
        ),
      ),
    ],
  );
});
