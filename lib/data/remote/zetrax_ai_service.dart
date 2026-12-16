import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';
import '../local/app_database.dart';

class AiChatTurn {
  const AiChatTurn({
    required this.role,
    required this.content,
    this.modelDisplayName,
    this.rolledFrom = const <String>[],
  });

  /// `'user'` | `'assistant'`
  final String role;
  final String content;
  final String? modelDisplayName;
  final List<String> rolledFrom;
}

class AiChatReply {
  const AiChatReply({
    required this.reply,
    required this.modelUsed,
    required this.modelDisplayName,
    required this.rolledFrom,
  });

  final String reply;
  final String modelUsed;
  final String modelDisplayName;
  final List<String> rolledFrom;
}

class AiSmartExtraction {
  const AiSmartExtraction({
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.title,
    required this.note,
    required this.modelDisplayName,
    this.walletHint,
    this.confidence = 0.9,
  });

  final String type;
  final int amount;
  final String categoryId;
  final String title;
  final String note;
  final String? walletHint;
  final String modelDisplayName;
  final double confidence;
}

class AiModelPoolStatus {
  const AiModelPoolStatus({
    required this.modelId,
    required this.displayName,
    required this.isNext,
    required this.inCooldown,
    required this.totalRequests,
  });

  final String modelId;
  final String displayName;
  final bool isNext;
  final bool inCooldown;
  final int totalRequests;
}

/// Client gateway to Supabase Edge Function `zetrax-ai` (`PRD.md` §4, §6.6, §6.7, §6.11).
/// Never holds any Gemini API key in Flutter; server automatically rotates across
/// Gemini 2.5 Flash Lite -> 2.5 Flash -> 3 Flash -> 3.5 Flash -> 3.5 Flash Lite when quota runs out.
class ZetraxAiService {
  ZetraxAiService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  Map<String, String> _buildHeaders() {
    final session = SupabaseConfig.currentSession;
    return <String, String>{
      'Content-Type': 'application/json',
      'apikey': SupabaseConfig.publishableKey,
      if (session != null) 'Authorization': 'Bearer ${session.accessToken}',
    };
  }

  /// Builds a privacy-minimized structured financial summary (`PRD.md` §6.11 Guardrail #3 & #4).
  /// Never includes user email, phone number, or peer chat messages.
  Future<Map<String, dynamic>> buildStructuredContext(ZetraxDatabase db) async {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    final wallets = await (db.select(db.wallets)
          ..where((w) => w.isArchived.equals(false)))
        .get();
    final categories = {
      for (final c in await db.select(db.categories).get()) c.id: c.name,
    };
    final txs = await (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .get();
    final budgets = await db.select(db.budgets).get();
    final goals = await db.select(db.savingGoals).get();
    final installments = await (db.select(db.installments)
          ..where((i) => i.status.isNotValue('paidOff')))
        .get();

    var monthIncome = 0;
    var monthExpense = 0;
    final expByCat = <String, int>{};

    for (final tx in txs) {
      if (!tx.occurredAt.isBefore(monthStart)) {
        if (tx.type == 'income') {
          monthIncome += tx.amount;
        } else if (tx.type == 'expense') {
          monthExpense += tx.amount;
          final catName = categories[tx.categoryId] ?? 'Lainnya';
          expByCat[catName] = (expByCat[catName] ?? 0) + tx.amount;
        }
      }
    }

    final totalBalance = wallets.fold<int>(0, (s, w) => s + w.currentBalance);
    final sortedCats = expByCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return <String, dynamic>{
      'currency': 'IDR',
      'currentMonth': '${now.year}-${now.month.toString().padLeft(2, '0')}',
      'totalBalance': totalBalance,
      'monthlyIncome': monthIncome,
      'monthlyExpense': monthExpense,
      'monthlyNet': monthIncome - monthExpense,
      'wallets': [
        for (final w in wallets)
          {'name': w.name, 'type': w.type, 'balance': w.currentBalance},
      ],
      'topExpenseCategoriesThisMonth': [
        for (final e in sortedCats.take(6))
          {'category': e.key, 'amount': e.value},
      ],
      'budgets': [
        for (final b in budgets)
          {
            'category': categories[b.categoryId] ?? b.categoryId,
            'monthlyLimit': b.limitAmount,
            'spentThisMonth': expByCat[categories[b.categoryId] ?? ''] ?? 0,
          },
      ],
      'savingGoals': [
        for (final g in goals)
          {
            'name': g.name,
            'currentAmount': g.currentAmount,
            'targetAmount': g.targetAmount,
          },
      ],
      'activeInstallments': [
        for (final i in installments)
          {
            'name': i.name,
            'monthlyAmount': i.monthlyAmount,
            'paidTenor': i.paidTenor,
            'totalTenor': i.totalTenor,
            'dueDay': i.dueDay,
          },
      ],
      'recentTransactions': [
        for (final t in txs.take(12))
          {
            'date': t.occurredAt.toIso8601String().split('T').first,
            'type': t.type,
            'title': t.title,
            'category': categories[t.categoryId] ?? t.type,
            'amount': t.amount,
          },
      ],
    };
  }

  Future<AiChatReply> sendChatMessage({
    required String message,
    required Map<String, dynamic> financialContext,
    List<AiChatTurn> history = const <AiChatTurn>[],
    bool isShortInsight = false,
  }) async {
    final resp = await _http
        .post(
          Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
          headers: _buildHeaders(),
          body: jsonEncode({
            'mode': isShortInsight ? 'insight' : 'chat',
            'message': message,
            'financialContext': financialContext,
            'history': [
              for (final h in history)
                {'role': h.role, 'content': h.content},
            ],
          }),
        )
        .timeout(const Duration(seconds: 35));

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Gagal menghubungi Asisten AI.');
    }

    return AiChatReply(
      reply: (decoded['reply'] as String?) ?? '',
      modelUsed: (decoded['modelUsed'] as String?) ?? 'gemini-flash',
      modelDisplayName:
          (decoded['modelDisplayName'] as String?) ?? 'Gemini Flash',
      rolledFrom: ((decoded['rolledFrom'] as List<dynamic>?) ?? const [])
          .map((e) => '$e')
          .toList(),
    );
  }

  Future<AiSmartExtraction> parseVoiceTranscript({
    required String transcript,
    required List<String> walletNames,
  }) async {
    final resp = await _http
        .post(
          Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
          headers: _buildHeaders(),
          body: jsonEncode({
            'mode': 'parse_voice',
            'transcript': transcript,
            'walletNames': walletNames,
          }),
        )
        .timeout(const Duration(seconds: 30));

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Gagal mengekstrak suara.');
    }

    final r = (decoded['result'] as Map<String, dynamic>?) ?? const {};
    return AiSmartExtraction(
      type: _validType(r['type'] as String?),
      amount: ((r['amount'] as num?)?.toInt() ?? 0).abs(),
      categoryId: (r['categoryId'] as String?) ?? 'cat_other_exp',
      walletHint: r['walletHint'] as String?,
      title: ((r['title'] as String?)?.trim().isNotEmpty ?? false)
          ? (r['title'] as String).trim()
          : 'Transaksi Suara',
      note: ((r['note'] as String?)?.trim().isNotEmpty ?? false)
          ? (r['note'] as String).trim()
          : transcript,
      modelDisplayName:
          (decoded['modelDisplayName'] as String?) ?? 'Gemini Flash',
      confidence: (r['confidence'] as num?)?.toDouble() ?? 0.9,
    );
  }

  Future<AiSmartExtraction> parseReceipt({
    String? imageBase64,
    String mimeType = 'image/jpeg',
    String? ocrText,
  }) async {
    final resp = await _http
        .post(
          Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
          headers: _buildHeaders(),
          body: jsonEncode(<String, dynamic>{
            'mode': 'parse_receipt',
            'imageBase64': ?imageBase64,
            'mimeType': mimeType,
            'ocrText': ?ocrText,
          }),
        )
        .timeout(const Duration(seconds: 35));

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode >= 300) {
      throw Exception(decoded['error'] ?? 'Gagal membaca struk belanja.');
    }

    final r = (decoded['result'] as Map<String, dynamic>?) ?? const {};
    final merchant = (r['merchant'] as String?)?.trim() ?? '';
    final rawTitle = (r['title'] as String?)?.trim() ?? '';
    final tax = (r['tax'] as num?)?.toInt() ?? 0;
    final baseNote = (r['note'] as String?)?.trim() ?? 'Hasil pindai struk AI';

    return AiSmartExtraction(
      type: _validType(r['type'] as String?),
      amount: ((r['amount'] as num?)?.toInt() ?? 0).abs(),
      categoryId: (r['categoryId'] as String?) ?? 'cat_shopping',
      title: rawTitle.isNotEmpty
          ? rawTitle
          : (merchant.isNotEmpty ? merchant : 'Struk Belanja'),
      note: tax > 0 ? '$baseNote (PPN Rp $tax)' : baseNote,
      modelDisplayName:
          (decoded['modelDisplayName'] as String?) ?? 'Gemini Flash',
      confidence: (r['confidence'] as num?)?.toDouble() ?? 0.9,
    );
  }

  Future<List<AiModelPoolStatus>> fetchModelPoolStatus() async {
    final resp = await _http
        .post(
          Uri.parse(SupabaseConfig.aiEdgeFunctionUrl),
          headers: _buildHeaders(),
          body: jsonEncode({'mode': 'model_status'}),
        )
        .timeout(const Duration(seconds: 12));

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (decoded['models'] as List<dynamic>?) ?? const [];
    final now = DateTime.now();

    return list.map((raw) {
      final m = raw as Map<String, dynamic>;
      final cdStr = m['cooldown_until'] as String?;
      final cd = cdStr != null ? DateTime.tryParse(cdStr) : null;
      return AiModelPoolStatus(
        modelId: (m['model_id'] as String?) ?? '',
        displayName: (m['display_name'] as String?) ?? '',
        isNext: (m['is_next'] as bool?) ?? false,
        inCooldown: cd != null && cd.isAfter(now),
        totalRequests: (m['total_requests'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  String _validType(String? raw) {
    if (raw == 'income' || raw == 'transfer') return raw!;
    return 'expense';
  }
}
