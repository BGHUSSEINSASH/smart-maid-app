import '../core/api/api_client.dart';
import '../core/session/session_store.dart';

/// خدمات الخادم (المستحقات، النزاعات، المساعد) — بلا أي بديل تجريبي:
/// كل فشل يُعاد كرسالة خطأ للمستخدم.
class TrustRepository {
  TrustRepository._();

  // ---------- Settlements ----------

  static Future<List<SettlementRecord>> settlementHistory() async {
    await _auth();
    final res = await ApiClient.get('/settlements/history');
    final list = (res['records'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SettlementRecord.fromJson)
        .toList();
  }

  // ---------- AI Assistant ----------

  /// المساعد يعمل فقط عند تهيئة مزوّد النموذج على الخادم.
  /// يرمي [ApiException] بالرسالة المناسبة إن لم يكن متاحاً.
  static Future<String> askAi(String message) async {
    await _auth();
    final res = await ApiClient.post('/ai/chat', {
      'message': message,
    }, timeout: const Duration(seconds: 25));
    final reply = res['reply']?.toString();
    if (reply == null || reply.trim().isEmpty) {
      throw const ApiException('لا يوجد رد من المساعد حالياً');
    }
    return reply;
  }

  // ---------- Disputes ----------

  static Future<void> openDispute({
    required String bookingId,
    required String category,
    required String subject,
    required String detail,
  }) async {
    await _auth();
    await ApiClient.post('/disputes', {
      'bookingId': bookingId,
      'category': category,
      'subject': subject,
      'detail': detail,
    });
  }

  /// GET /disputes — the server already scopes the list to the signed-in
  /// user (admins see every dispute), so no filtering happens here.
  static Future<List<DisputeRecord>> myDisputes() async {
    await _auth();
    final res = await ApiClient.get('/disputes');
    final list = (res['disputes'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DisputeRecord.fromJson)
        .toList();
  }

  // ---------- SOS ----------

  /// تنبيه الطوارئ. الخادم هو مصدر الحقيقة: إن لم تكن قناة الاستقبال مفعّلة
  /// يردّ برقي 503 برسالة صريحة، فنعِد رسالته كما هي بدل ادّعاء أن فريقاً
  /// استلم التنبيه (مبدأ «لا ادعاءات غير مدعومة» في مراجعة المتاجر).
  static Future<SosResult> sendSos({
    required String location,
    required String message,
  }) async {
    await _auth();
    try {
      final res = await ApiClient.post('/sos', {
        'location': location,
        'message': message,
      });
      return SosResult(
        res['message']?.toString() ?? 'لا تأكيد من الخادم باستلام التنبيه.',
      );
    } on ApiException catch (e) {
      return SosResult(e.message);
    }
  }

  static Future<void> _auth() async {
    final token = await SessionStore.loadToken();
    if (token != null) ApiClient.setToken(token);
  }
}

class DisputeRecord {
  final String id;
  final String bookingId;
  final String category;
  final String subject;
  final String detail;
  final String status;
  final DateTime createdAt;

  const DisputeRecord({
    required this.id,
    required this.bookingId,
    required this.category,
    required this.subject,
    required this.detail,
    required this.status,
    required this.createdAt,
  });

  factory DisputeRecord.fromJson(Map<String, dynamic> j) => DisputeRecord(
    id: j['id']?.toString() ?? '',
    bookingId: j['bookingId']?.toString() ?? '',
    category: j['category']?.toString() ?? '',
    subject: j['subject']?.toString() ?? '',
    detail: j['detail']?.toString() ?? '',
    status: j['status']?.toString() ?? 'open',
    createdAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

class SosResult {
  final String message;
  const SosResult(this.message);
}

class SettlementRecord {
  final String month;
  final double totalEarnings;
  final double platformFee;
  final double netPayout;
  final int bookingsCount;
  final bool settled;

  const SettlementRecord({
    required this.month,
    required this.totalEarnings,
    required this.platformFee,
    required this.netPayout,
    required this.bookingsCount,
    this.settled = true,
  });

  factory SettlementRecord.fromJson(Map<String, dynamic> j) => SettlementRecord(
    month: j['month']?.toString() ?? '',
    totalEarnings: (j['totalEarnings'] as num?)?.toDouble() ?? 0,
    platformFee: (j['platformFee'] as num?)?.toDouble() ?? 0,
    netPayout: (j['netPayout'] as num?)?.toDouble() ?? 0,
    bookingsCount: (j['bookingsCount'] as num?)?.toInt() ?? 0,
    settled: j['settled'] == true,
  );
}

/// سجل التدقيق على الخادم — للمسؤول فقط، والخادم يرفض أي دور آخر.
class AuditRepository {
  AuditRepository._();

  static Future<List<AuditServerEntry>> entries({int limit = 100}) async {
    final token = await SessionStore.loadToken();
    if (token != null) ApiClient.setToken(token);
    final res = await ApiClient.get('/audit?limit=$limit');
    final list = (res['entries'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AuditServerEntry.fromJson)
        .toList();
  }
}

class AuditServerEntry {
  final String id;
  final String action;
  final String description;
  final String? userId;
  final DateTime timestamp;

  const AuditServerEntry({
    required this.id,
    required this.action,
    required this.description,
    this.userId,
    required this.timestamp,
  });

  factory AuditServerEntry.fromJson(Map<String, dynamic> j) => AuditServerEntry(
    id: j['id']?.toString() ?? '',
    action: j['action']?.toString() ?? '',
    description: j['description']?.toString() ?? '',
    userId: j['userId']?.toString(),
    timestamp:
        DateTime.tryParse(j['timestamp']?.toString() ?? '') ?? DateTime.now(),
  );
}
