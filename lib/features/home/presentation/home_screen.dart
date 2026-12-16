import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/guest_guard.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/collapsing_large_header.dart';
import 'widgets/ai_insight_banner.dart';
import 'widgets/cashflow_chart_card.dart';
import 'widgets/category_donut_card.dart';
import 'widgets/dashboard_goal_installment_cards.dart';
import 'widgets/period_summary_section.dart';
import 'widgets/total_balance_card.dart';

/// Tab 1: Beranda (`01 · Beranda` & `02 · Beranda — ringkas` in Figma).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await ref.read(supabaseSyncServiceProvider).syncOnLoginOrRefresh();
    ref.invalidate(dashboardSnapshotProvider);
    await ref.read(dashboardSnapshotProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isGuest = ref.watch(isGuestModeProvider);
    final userPref = ref.watch(userPreferencesProvider).asData?.value;
    final displayName = isGuest
        ? context.tr('Tamu', 'Guest')
        : (userPref?.displayName ?? 'Al');
    final selectedPeriod = ref.watch(summaryPeriodProvider);
    final isBalanceHidden = ref.watch(isBalanceHiddenProvider);
    final snapshotAsync = ref.watch(dashboardSnapshotProvider);

    final scrollPhysics = PlatformInfo.isIOS
        ? const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics())
        : const AlwaysScrollableScrollPhysics();

    Widget scrollBody = CustomScrollView(
      controller: _scrollController,
      physics: scrollPhysics,
      slivers: [
        if (PlatformInfo.isIOS)
          CupertinoSliverRefreshControl(onRefresh: _onRefresh),
        CollapsingLargeHeader(
          largeTitle: context.tr('Halo, $displayName', 'Hi, $displayName'),
          subtitle: DateFormatter.formatFullDate(DateTime.now()),
        ),
        snapshotAsync.when(
          loading: () => SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenPadding,
            ),
            sliver: SliverToBoxAdapter(
              child: _DashboardSkeleton(surfaceColor: c.surface),
            ),
          ),
          error: (err, _) => SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppSpacing.brCard,
                ),
                child: Column(
                  children: [
                    Text(
                      context.tr(
                        'Gagal memuat ringkasan keuangan',
                        'Failed to load financial summary',
                      ),
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$err',
                      style: AppTypography.footnote.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 16),
                    AdaptiveButton(
                      onPressed: _onRefresh,
                      label: context.tr('Coba lagi', 'Try again'),
                      color: c.brand,
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (snap) => SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              4,
              AppSpacing.screenPadding,
              AppSpacing.bottomScrollClearance,
            ),
            sliver: SliverList.list(
              children: [
                TotalBalanceCard(
                  totalBalance: snap.totalBalance,
                  changePercent: snap.changePercent,
                  isHidden: isBalanceHidden,
                  onToggleHidden: () {
                    ref
                        .read(balanceMaskOverrideProvider.notifier)
                        .toggle(isBalanceHidden);
                  },
                ),
                const SizedBox(height: 14),
                AiInsightBannerCard(
                  snapshot: snap,
                  onOpenAssistant: () {
                    if (!requireLoginForFeature(
                      context,
                      ref,
                      featureName: context.tr('Asisten AI', 'AI Assistant'),
                    )) {
                      return;
                    }
                    context.push('/ai-assistant');
                  },
                ),
                const SizedBox(height: 18),
                PeriodSummarySection(
                  selectedPeriod: selectedPeriod,
                  periodLabel: snap.periodLabel,
                  incomeAmount: snap.periodIncome,
                  expenseAmount: snap.periodExpense,
                  isBalanceHidden: isBalanceHidden,
                  onPeriodChanged: (period) {
                    ref.read(summaryPeriodProvider.notifier).select(period);
                  },
                ),
                const SizedBox(height: 16),
                RepaintBoundary(
                  child: CashflowChartCard(
                    points: snap.cashflowPoints,
                    deltaAmount: snap.cashflowDelta,
                    isBalanceHidden: isBalanceHidden,
                  ),
                ),
                const SizedBox(height: 16),
                RepaintBoundary(
                  child: CategoryDonutCard(
                    shares: snap.categoryShares,
                    centerLabel: selectedPeriod.name == 'week'
                        ? context.tr('Minggu ini', 'This week')
                        : context.tr('Bulan ini', 'This month'),
                  ),
                ),
                if (snap.primaryGoal != null) ...[
                  const SizedBox(height: 16),
                  SavingGoalPreviewCard(
                    goal: snap.primaryGoal!,
                    isBalanceHidden: isBalanceHidden,
                    onTap: () => context.go('/budgets'),
                  ),
                ],
                if (snap.nextInstallment != null) ...[
                  const SizedBox(height: 16),
                  NextInstallmentPreviewCard(
                    installment: snap.nextInstallment!,
                    isBalanceHidden: isBalanceHidden,
                    onTap: () => context.go('/budgets'),
                  ),
                ],
                const SizedBox(height: 24),
                RecentTransactionsSection(
                  transactions: snap.recentTransactions,
                  isBalanceHidden: isBalanceHidden,
                  onSeeAll: () => context.go('/transactions'),
                  onTapTransaction: (item) =>
                      context.push('/transactions/${item.transaction.id}'),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (!PlatformInfo.isIOS) {
      scrollBody = RefreshIndicator(
        color: c.brand,
        onRefresh: _onRefresh,
        child: scrollBody,
      );
    }

    return ColoredBox(color: c.background, child: scrollBody);
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton({required this.surfaceColor});

  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 186,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: AppSpacing.brHero,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 81,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: AppSpacing.brCard,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Container(
                height: 81,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: AppSpacing.brCard,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          height: 230,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: AppSpacing.brCard,
          ),
        ),
      ],
    );
  }
}
