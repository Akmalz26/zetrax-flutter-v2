import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/models/finance_models.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';

/// Dashboard AI Financial Insight & Assistant Quick Entry Card (`PRD.md` §6.3 & §6.11).
class AiInsightBannerCard extends ConsumerStatefulWidget {
  const AiInsightBannerCard({
    super.key,
    required this.snapshot,
    required this.onOpenAssistant,
  });

  final DashboardSnapshot snapshot;
  final VoidCallback onOpenAssistant;

  @override
  ConsumerState<AiInsightBannerCard> createState() =>
      _AiInsightBannerCardState();
}

class _AiInsightBannerCardState extends ConsumerState<AiInsightBannerCard> {
  String? _aiSummary;
  String? _modelLabel;
  bool _loadingAi = false;

  String _computeInstantLocalInsight(BuildContext context, DashboardSnapshot s) {
    if (s.categoryShares.isNotEmpty) {
      final top = s.categoryShares.first;
      final catName = context.categoryLabel(top.name);
      return context.tr(
        'Pengeluaran terbesar periode ini ada di $catName (${top.percentage.toStringAsFixed(0)}%). Ketuk untuk analisis AI mendalam.',
        'Your top expense this period is $catName (${top.percentage.toStringAsFixed(0)}%). Tap for in-depth AI analysis.',
      );
    }
    return context.tr(
      'Tanya Asisten AI Zetrax untuk analisis arus kas & simulasi tabunganmu.',
      'Ask Zetrax AI Assistant for cashflow analysis & savings simulations.',
    );
  }

  Future<void> _fetchLiveInsight() async {
    if (_loadingAi) return;
    setState(() => _loadingAi = true);
    try {
      final db = ref.read(zetraxDatabaseProvider);
      final ai = ref.read(zetraxAiServiceProvider);
      final ctx = await ai.buildStructuredContext(db);
      final res = await ai.sendChatMessage(
        message: AppL10n.tr(
          'Berikan 1 insight singkat paling penting beserta saran hemat 1 kalimat dari keuanganku bulan ini.',
          'Give 1 brief key financial insight and a 1-sentence saving tip from my finances this month in English.',
        ),
        financialContext: ctx,
        isShortInsight: true,
      );
      if (mounted && res.reply.isNotEmpty) {
        setState(() {
          _aiSummary = res.reply;
          _modelLabel = res.modelDisplayName;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isGuest = ref.watch(isGuestModeProvider);
    final text = isGuest
        ? context.tr(
            'Mode Guest hanya mendukung transaksi Manual & Suara. Masuk untuk membuka Asisten AI.',
            'Guest mode only supports Manual & Voice transactions. Sign in to unlock AI Assistant.',
          )
        : (_aiSummary ?? _computeInstantLocalInsight(context, widget.snapshot));

    return InteractiveTapScale(
      onTap: widget.onOpenAssistant,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: AppSpacing.brCard,
          border: Border.all(color: c.brand.withValues(alpha: 0.18)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.brandSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                CupertinoIcons.sparkles,
                size: 19,
                color: c.brand,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        context.tr('Insight Asisten AI', 'AI Assistant Insight'),
                        style: AppTypography.footnote.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_modelLabel != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '• $_modelLabel',
                          style: AppTypography.caption.copyWith(
                            color: c.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const Spacer(),
                      GestureDetector(
                        onTap: isGuest
                            ? widget.onOpenAssistant
                            : _fetchLiveInsight,
                        behavior: HitTestBehavior.opaque,
                        child: isGuest
                            ? Icon(
                                CupertinoIcons.lock,
                                size: 15,
                                color: c.muted,
                              )
                            : (_loadingAi
                                ? const CupertinoActivityIndicator(radius: 7)
                                : Icon(
                                    CupertinoIcons.arrow_2_circlepath,
                                    size: 15,
                                    color: c.muted,
                                  )),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: AppTypography.footnote.copyWith(
                      color: c.ink,
                      height: 1.38,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
