import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/supabase_config.dart';
import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/remote/zetrax_ai_service.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Asisten Keuangan AI (`PRD.md` §6.11):
/// Calls Supabase Edge Function `zetrax-ai` with Rolling Gemini Pool
/// (`2.5 Flash Lite -> 2.5 Flash -> 3 Flash -> 3.5 Flash -> 3.5 Flash Lite`),
/// strict personal-finance guardrails, quick prompt chips, and feedback controls.
class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<AiChatTurn> _messages = <AiChatTurn>[];
  final Set<int> _flaggedIndices = <int>{};
  bool _isSending = false;
  String? _activeConversationId;

  static const List<String> _quickPromptsId = <String>[
    'Berapa pengeluaran makan & minum bulan ini?',
    'Analisis arus kas & beri 3 saran hemat praktis',
    'Bagaimana progres Dana Darurat & cicilanku?',
    'Dompet mana yang saldonya paling besar saat ini?',
  ];

  static const List<String> _quickPromptsEn = <String>[
    'How much did I spend on food & drink this month?',
    'Analyze my cashflow & give 3 practical saving tips',
    'How are my Emergency Fund & installments progressing?',
    'Which wallet currently has the highest balance?',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    HapticFeedback.selectionClick();
    _inputCtrl.clear();
    final priorHistory = List<AiChatTurn>.from(_messages);

    setState(() {
      _messages.add(AiChatTurn(role: 'user', content: text));
      _isSending = true;
    });
    _scrollToBottom();

    try {
      final db = ref.read(zetraxDatabaseProvider);
      final aiService = ref.read(zetraxAiServiceProvider);
      final contextData = await aiService.buildStructuredContext(db);
      final response = await aiService.sendChatMessage(
        message: text,
        financialContext: contextData,
        history: priorHistory,
      );

      if (!mounted) return;
      setState(() {
        _messages.add(
          AiChatTurn(
            role: 'assistant',
            content: response.reply,
            modelDisplayName: response.modelDisplayName,
            rolledFrom: response.rolledFrom,
          ),
        );
      });
      unawaited(
        _persistCloudTurn(
          userText: text,
          assistantText: response.reply,
          modelUsed: response.modelUsed,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          AiChatTurn(
            role: 'assistant',
            content:
                'Maaf, koneksi ke Asisten AI sedang terkendala: ${e.toString().replaceFirst('Exception: ', '')}',
            modelDisplayName: 'Offline Fallback',
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _persistCloudTurn({
    required String userText,
    required String assistantText,
    required String modelUsed,
  }) async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;

    try {
      if (_activeConversationId == null) {
        final conv = await client
            .from('ai_conversations')
            .insert({
              'user_id': user.id,
              'title': userText.length > 48
                  ? '${userText.substring(0, 48)}...'
                  : userText,
            })
            .select('id')
            .single();
        _activeConversationId = conv['id'] as String?;
      }
      final convId = _activeConversationId;
      if (convId == null) return;

      await client.from('ai_messages').insert([
        {
          'conversation_id': convId,
          'user_id': user.id,
          'role': 'user',
          'content': userText,
        },
        {
          'conversation_id': convId,
          'user_id': user.id,
          'role': 'assistant',
          'content': assistantText,
          'model_used': modelUsed,
        },
      ]);
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _showModelPoolDialog() async {
    HapticFeedback.selectionClick();
    List<AiModelPoolStatus> models = const [];
    try {
      models = await ref.read(zetraxAiServiceProvider).fetchModelPoolStatus();
    } catch (_) {}

    if (!mounted) return;
    final summary = models.isEmpty
        ? 'Rolling Engine aktif di Edge Function:\n'
            '1. Gemini 2.5 Flash Lite\n'
            '2. Gemini 2.5 Flash\n'
            '3. Gemini 3 Flash\n'
            '4. Gemini 3.5 Flash\n'
            '5. Gemini 3.5 Flash Lite\n\n'
            'Otomatis berpindah (rolling) jika kuota token salah satu model habis.'
        : models
            .map((m) {
              final pointer = m.isNext ? '▶ ' : '• ';
              final state = m.inCooldown ? 'Cooldown' : 'Siap';
              return '$pointer${m.displayName} — $state (${m.totalRequests} req)';
            })
            .join('\n');

    AdaptiveAlertDialog.show(
      context: context,
      title: 'Status Rolling Model Gemini',
      message: summary,
      icon: PlatformInfo.isIOS26OrHigher()
          ? 'cpu'
          : Icons.auto_awesome_rounded,
      actions: [
        AlertAction(
          title: 'Tutup',
          style: AlertActionStyle.primary,
          onPressed: () {},
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isGuest = ref.watch(isGuestModeProvider);
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    if (isGuest) {
      return AdaptiveScaffold(
        backgroundColor: c.background,
        appBar: AdaptiveAppBar(
          title: context.tr('Asisten AI', 'AI Assistant'),
          useNativeToolbar: true,
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              topPad,
              AppSpacing.screenPadding,
              32,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppSpacing.brCard,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        CupertinoIcons.lock_shield,
                        size: 32,
                        color: c.brand,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      context.tr(
                        'Asisten AI Memerlukan Login',
                        'AI Assistant Requires Login',
                      ),
                      textAlign: TextAlign.center,
                      style: AppTypography.title2.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Di mode Guest, Anda hanya dapat mencoba pencatatan transaksi Manual dan Suara. Masuk atau buat akun untuk menggunakan Asisten Keuangan AI.',
                        'In Guest mode, you can only try Manual and Voice transactions. Sign in or create an account to unlock the AI Financial Assistant.',
                      ),
                      textAlign: TextAlign.center,
                      style: AppTypography.footnote.copyWith(
                        color: c.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: AdaptiveButton(
                        onPressed: () => context.push('/login'),
                        label: context.tr(
                          'Masuk / Daftar Sekarang',
                          'Sign In / Sign Up Now',
                        ),
                        color: c.brand,
                        textColor: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final quickPrompts = context.isEn ? _quickPromptsEn : _quickPromptsId;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Asisten AI', 'AI Assistant'),
        useNativeToolbar: true,
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'cpu',
            icon: Icons.memory_rounded,
            label: context.tr('Status Model', 'Model Status'),
            onPressed: _showModelPoolDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollCtrl,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                topPad,
                AppSpacing.screenPadding,
                20,
              ),
              children: [
                // Intro & Guardrail Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppSpacing.brCard,
                    border: Border.all(
                      color: c.brand.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const ZetraxBrandLogo(size: 46, showSurfaceBadge: true),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr(
                                    'Asisten Keuangan Zetrax',
                                    'Zetrax Financial Assistant',
                                  ),
                                  style: AppTypography.bodyEmphasized.copyWith(
                                    color: c.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.tr(
                                    'Gemini Rolling Engine • Aman lewat Edge Function',
                                    'Gemini Rolling Engine • Secured via Edge Function',
                                  ),
                                  style: AppTypography.caption.copyWith(
                                    color: c.brand,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          'Tanyakan ringkasan pengeluaran, analisis anggaran, atau simulasi tabungan berdasarkan data nyatamu. Asisten hanya menjawab topik keuangan pribadi & bukan penasihat berlisensi.',
                          'Ask for spending summaries, budget analysis, or savings simulations based on your real data. This assistant only covers personal finance and is not a licensed advisor.',
                        ),
                        style: AppTypography.footnote.copyWith(
                          color: c.muted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final prompt in quickPrompts)
                            GestureDetector(
                              onTap: () => _sendMessage(prompt),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: c.brandSoft,
                                  borderRadius: AppSpacing.brPill,
                                ),
                                child: Text(
                                  prompt,
                                  style: AppTypography.caption.copyWith(
                                    color: c.brand,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < _messages.length; i++)
                  _ChatBubble(
                    turn: _messages[i],
                    isFlagged: _flaggedIndices.contains(i),
                    onFlagInaccurate: () {
                      HapticFeedback.lightImpact();
                      setState(() => _flaggedIndices.add(i));
                      ZetraxToast.show(
                        context,
                        message:
                            'Terima kasih, masukan kualitas respons telah dicatat.',
                        type: ZetraxToastType.info,
                      );
                    },
                  ),
                if (_isSending)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: AppSpacing.brCard,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CupertinoActivityIndicator(radius: 9),
                          const SizedBox(width: 10),
                          Text(
                            context.tr(
                              'Menganalisis data keuanganmu...',
                              'Analyzing your financial data...',
                            ),
                            style: AppTypography.footnote.copyWith(
                              color: c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Input composer bar
          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              10,
              AppSpacing.screenPadding,
              bottomInset + 12,
            ),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: c.surfaceSecondary,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _sendMessage,
                      style: AppTypography.body.copyWith(color: c.ink),
                      decoration: InputDecoration(
                        hintText: context.tr(
                          'Tanya soal keuanganmu...',
                          'Ask about your finances...',
                        ),
                        hintStyle: AppTypography.body.copyWith(color: c.muted),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: AdaptiveButton.sfSymbol(
                    onPressed: _isSending
                        ? null
                        : () => _sendMessage(_inputCtrl.text),
                    sfSymbol: const SFSymbol(
                      'arrow.up',
                      size: 17,
                      color: Colors.white,
                    ),
                    color: c.brand,
                    useSmoothRectangleBorder: false,
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.turn,
    required this.isFlagged,
    required this.onFlagInaccurate,
  });

  final AiChatTurn turn;
  final bool isFlagged;
  final VoidCallback onFlagInaccurate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUser = turn.role == 'user';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.82,
            ),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isUser ? c.brand : c.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isUser ? 18 : 6),
                bottomRight: Radius.circular(isUser ? 6 : 18),
              ),
            ),
            child: SelectableText(
              turn.content,
              style: AppTypography.subheadline.copyWith(
                color: isUser ? Colors.white : c.ink,
                height: 1.45,
              ),
            ),
          ),
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (turn.modelDisplayName != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        turn.modelDisplayName!,
                        style: AppTypography.caption.copyWith(
                          color: c.brand,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: isFlagged ? null : onFlagInaccurate,
                    child: Text(
                      isFlagged
                          ? context.tr('Dilaporkan', 'Reported')
                          : context.tr(
                              'Respons kurang tepat',
                              'Inaccurate response',
                            ),
                      style: AppTypography.caption.copyWith(
                        color: c.muted,
                        fontSize: 11,
                        decoration:
                            isFlagged ? null : TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
