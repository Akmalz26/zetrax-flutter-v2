import 'dart:convert';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../providers/app_providers.dart';

class SmartCaptureResult {
  const SmartCaptureResult({
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.title,
    required this.note,
    required this.source,
    this.walletHint,
    this.attachmentPath,
  });

  final String type;
  final int amount;
  final String categoryId;
  final String title;
  final String note;
  final String source;
  final String? walletHint;
  final String? attachmentPath;
}

/// Live AI-powered Voice Transaction (`PRD.md` §6.6) & Receipt Scanner (`PRD.md` §6.7)
/// connected to Supabase Edge Function `zetrax-ai` (Rolling Gemini Engine).
/// Always presents an editable confirmation preview before saving!
class SmartCapturePreviewSheet extends ConsumerStatefulWidget {
  const SmartCapturePreviewSheet({
    super.key,
    required this.isVoice,
  });

  final bool isVoice;

  @override
  ConsumerState<SmartCapturePreviewSheet> createState() =>
      _SmartCapturePreviewSheetState();
}

class _SmartCapturePreviewSheetState
    extends ConsumerState<SmartCapturePreviewSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  final SpeechToText _speech = SpeechToText();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _transcriptCtrl = TextEditingController();

  bool _isListening = false;
  bool _isAnalyzing = false;
  String? _statusMessage;
  String? _modelBadge;
  SmartCaptureResult? _extractedResult;

  static const List<String> _voiceExamples = <String>[
    'Tadi beli kopi susu oat dua puluh delapan ribu pakai GoPay',
    'Terima gaji freelance tujuh ratus lima puluh ribu ke Bank Jago',
  ];

  static const List<String> _receiptOcrSamples = <String>[
    'KOPI KENANGAN\n1x Es Kopi Kenangan Mantan Rp 24.000\n1x Roti Coklat Klasik Rp 15.000\nPB1 10% Rp 3.900\nTOTAL BAYAR Rp 42.900',
    'SUPERINDO SWALAYAN\nBeras Premium 5kg Rp 74.500\nMinyak Goreng 2L Rp 36.500\nTelur Ayam 1kg Rp 29.000\nTOTAL Rp 140.000',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _speech.stop();
    _transcriptCtrl.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _toggleMicrophone() async {
    HapticFeedback.mediumImpact();
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_transcriptCtrl.text.trim().isNotEmpty) {
        await _analyzeVoiceWithGemini(_transcriptCtrl.text.trim());
      }
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _isListening = false;
              _statusMessage =
                  'Mikrofon tidak tersedia (${err.errorMsg}). Kamu tetap bisa mengetik atau memilih contoh ucapan.';
            });
          }
        },
      );

      if (!available) {
        setState(() {
          _statusMessage =
              'Izin pengenalan suara belum aktif di perangkat ini. Ketik kalimat transaksi atau pilih contoh di bawah.';
        });
        return;
      }

      setState(() {
        _isListening = true;
        _statusMessage = 'Mendengarkan... Ketuk mikrofon lagi bila selesai.';
      });

      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: 'id_ID',
          listenMode: ListenMode.dictation,
        ),
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _transcriptCtrl.text = res.recognizedWords;
          });
          if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
            setState(() => _isListening = false);
            _analyzeVoiceWithGemini(res.recognizedWords.trim());
          }
        },
      );
    } catch (_) {
      setState(() {
        _isListening = false;
        _statusMessage =
            'Mikrofon tidak dapat diakses pada simulator ini. Gunakan kolom teks atau contoh cepat di bawah.';
      });
    }
  }

  Future<void> _analyzeVoiceWithGemini(String transcript) async {
    if (transcript.trim().isEmpty || _isAnalyzing) return;
    setState(() {
      _isAnalyzing = true;
      _statusMessage = 'Mengekstrak nominal & kategori dengan Gemini AI...';
    });

    try {
      final wallets = ref.read(walletsProvider).asData?.value ?? const [];
      final ai = ref.read(zetraxAiServiceProvider);
      final extracted = await ai.parseVoiceTranscript(
        transcript: transcript,
        walletNames: [for (final w in wallets) w.name],
      );

      if (!mounted) return;
      setState(() {
        _modelBadge = extracted.modelDisplayName;
        _statusMessage = null;
        _extractedResult = SmartCaptureResult(
          type: extracted.type,
          amount: extracted.amount,
          categoryId: extracted.categoryId,
          title: extracted.title,
          note: extracted.note,
          walletHint: extracted.walletHint,
          source: 'voice',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Gagal ekstraksi AI: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _pickReceiptAndAnalyze(ImageSource source) async {
    HapticFeedback.mediumImpact();
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 82,
      );
      if (file == null) return;

      setState(() {
        _isAnalyzing = true;
        _statusMessage = 'Memindai foto struk dengan Gemini Vision...';
      });

      final bytes = await file.readAsBytes();
      final b64 = base64Encode(bytes);
      final lower = file.path.toLowerCase();
      final mime = lower.endsWith('.png') ? 'image/png' : 'image/jpeg';

      final ai = ref.read(zetraxAiServiceProvider);
      final extracted = await ai.parseReceipt(
        imageBase64: b64,
        mimeType: mime,
      );

      if (!mounted) return;
      setState(() {
        _modelBadge = extracted.modelDisplayName;
        _statusMessage = null;
        _extractedResult = SmartCaptureResult(
          type: extracted.type,
          amount: extracted.amount,
          categoryId: extracted.categoryId,
          title: extracted.title,
          note: extracted.note,
          attachmentPath: file.path,
          source: 'scan',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Kamera/galeri tidak tersedia atau gagal dibaca: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _analyzeSampleReceiptOcr(String ocrSample) async {
    if (_isAnalyzing) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isAnalyzing = true;
      _statusMessage = 'Mengekstrak teks struk dengan Gemini AI...';
    });

    try {
      final ai = ref.read(zetraxAiServiceProvider);
      final extracted = await ai.parseReceipt(ocrText: ocrSample);
      if (!mounted) return;
      setState(() {
        _modelBadge = extracted.modelDisplayName;
        _statusMessage = null;
        _extractedResult = SmartCaptureResult(
          type: extracted.type,
          amount: extracted.amount,
          categoryId: extracted.categoryId,
          title: extracted.title,
          note: extracted.note,
          source: 'scan',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Gagal ekstraksi struk: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        12,
        AppSpacing.screenPadding,
        bottomInset + viewInsets + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 5,
                decoration: BoxDecoration(
                  color: c.softAccent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.isVoice
                        ? context.tr(
                            'Catat dengan Suara AI',
                            'Record with AI Voice',
                          )
                        : context.tr(
                            'Pindai Struk (Gemini Vision)',
                            'Scan Receipt (Gemini Vision)',
                          ),
                    style: AppTypography.title2.copyWith(color: c.ink),
                  ),
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: AdaptiveButton.sfSymbol(
                    onPressed: () => Navigator.of(context).pop(),
                    sfSymbol: SFSymbol('multiply', size: 16, color: c.ink),
                    useSmoothRectangleBorder: false,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              widget.isVoice
                  ? context.tr(
                      'Ucapkan transaksi dalam Bahasa Indonesia. Hasil diekstrak oleh Gemini AI & selalu dikonfirmasi sebelum disimpan.',
                      'Speak your transaction naturally. Extracted by Gemini AI & always confirmed before saving.',
                    )
                  : context.tr(
                      'Ambil foto struk belanja dari kamera/galeri untuk ekstraksi otomatis lewat Gemini Vision.',
                      'Capture a receipt photo from camera/gallery for automatic extraction via Gemini Vision.',
                    ),
              style: AppTypography.footnote.copyWith(color: c.muted),
            ),
            const SizedBox(height: 18),
            if (widget.isVoice) ...[
              Center(
                child: GestureDetector(
                  onTap: _toggleMicrophone,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final activeScale = _isListening
                          ? 1.0 + (_pulseController.value * 0.14)
                          : 1.0;
                      return Transform.scale(scale: activeScale, child: child);
                    },
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: _isListening ? c.expense : c.brand,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (_isListening ? c.expense : c.brand)
                                .withValues(alpha: 0.28),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        _isListening
                            ? CupertinoIcons.stop_fill
                            : CupertinoIcons.mic_fill,
                        size: 32,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: AppSpacing.brCompact,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _transcriptCtrl,
                        style: AppTypography.subheadline.copyWith(color: c.ink),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'Atau ketik kalimat ucapan (mis. "Beli kopi 28rb pakai GoPay")',
                            'Or type a sentence (e.g. "Bought coffee 28k via GoPay")',
                          ),
                          hintStyle: AppTypography.footnote.copyWith(
                            color: c.muted,
                          ),
                          border: InputBorder.none,
                        ),
                        onSubmitted: _analyzeVoiceWithGemini,
                      ),
                    ),
                    TextButton(
                      onPressed: _isAnalyzing
                          ? null
                          : () => _analyzeVoiceWithGemini(_transcriptCtrl.text),
                      child: Text(
                        context.tr('Ekstrak AI', 'AI Extract'),
                        style: AppTypography.footnote.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < _voiceExamples.length; i++)
                    GestureDetector(
                      onTap: () {
                        _transcriptCtrl.text = _voiceExamples[i];
                        _analyzeVoiceWithGemini(_voiceExamples[i]);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.brandSoft,
                          borderRadius: AppSpacing.brPill,
                        ),
                        child: Text(
                          context.tr(
                            'Uji Contoh Suara ${i + 1}',
                            'Try Voice Sample ${i + 1}',
                          ),
                          style: AppTypography.caption.copyWith(
                            color: c.brand,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: AdaptiveButton(
                        onPressed: _isAnalyzing
                            ? null
                            : () => _pickReceiptAndAnalyze(ImageSource.camera),
                        label: context.tr('Kamera', 'Camera'),
                        color: c.brand,
                        textColor: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: AdaptiveButton(
                        onPressed: _isAnalyzing
                            ? null
                            : () => _pickReceiptAndAnalyze(ImageSource.gallery),
                        label: context.tr('Pilih Galeri', 'Gallery'),
                        color: c.brandSoft,
                        textColor: c.brand,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  GestureDetector(
                    onTap: () => _analyzeSampleReceiptOcr(_receiptOcrSamples[0]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        'Uji Struk Kopi Kenangan (Live AI)',
                        style: AppTypography.caption.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _analyzeSampleReceiptOcr(_receiptOcrSamples[1]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        'Uji Struk Superindo (Live AI)',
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
            if (_isAnalyzing || _statusMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: AppSpacing.brCompact,
                ),
                child: Row(
                  children: [
                    if (_isAnalyzing) ...[
                      const CupertinoActivityIndicator(radius: 9),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        _statusMessage ??
                            context.tr('Memproses...', 'Processing...'),
                        style: AppTypography.footnote.copyWith(color: c.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_extractedResult != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: AppSpacing.brCompact,
                  border: Border.all(color: c.brand.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          context.tr(
                            'HASIL EKSTRAKSI AI',
                            'AI EXTRACTION RESULT',
                          ),
                          style: AppTypography.eyebrow.copyWith(
                            color: c.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (_modelBadge != null)
                          Text(
                            _modelBadge!,
                            style: AppTypography.caption.copyWith(
                              color: c.muted,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _extractedResult!.title,
                            style: AppTypography.bodyEmphasized.copyWith(
                              color: c.ink,
                            ),
                          ),
                        ),
                        Text(
                          CurrencyFormatter.formatRupiah(
                            _extractedResult!.amount,
                          ),
                          style: AppTypography.bodyEmphasized.tabular.copyWith(
                            color: _extractedResult!.type == 'income'
                                ? c.income
                                : c.brand,
                          ),
                        ),
                      ],
                    ),
                    if (_extractedResult!.note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _extractedResult!.note,
                        style: AppTypography.caption.copyWith(color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: AdaptiveButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(context).pop(_extractedResult);
                  },
                  label: context.tr(
                    'Lanjut ke Konfirmasi & Edit',
                    'Continue to Confirm & Edit',
                  ),
                  color: c.brand,
                  textColor: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
