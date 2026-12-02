import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_store.dart';
import 'api_client.dart';

/// كتابة لم يقبلها الخادم بعد (انقطاع شبكة)، محفوظة على الجهاز لإعادة إرسالها.
class PendingWrite {
  final String id;

  /// 'POST' | 'PATCH' | 'DELETE'
  final String method;
  final String path;
  final Map<String, dynamic> body;

  /// وصف قصير يظهر في شارة «بانتظار الإرسال» — مثل «تقييم خدمة».
  final String label;
  final DateTime at;

  const PendingWrite({
    required this.id,
    required this.method,
    required this.path,
    required this.label,
    this.body = const {},
    required this.at,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'method': method,
    'path': path,
    'label': label,
    'body': body,
    'at': at.millisecondsSinceEpoch,
  };

  factory PendingWrite.fromJson(Map<String, dynamic> j) => PendingWrite(
    id: j['id'].toString(),
    method: j['method'].toString(),
    path: j['path'].toString(),
    label: j['label']?.toString() ?? 'إجراء',
    body: j['body'] is Map
        ? (j['body'] as Map).cast<String, dynamic>()
        : const {},
    at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num?)?.toInt() ?? 0),
  );
}

class OutboxResult {
  final int sent;

  /// أسباب رفض الخادم للكتابات التي حُذفت من الصف بعد إعادة الإرسال.
  final List<String> rejected;
  final bool stillOffline;

  const OutboxResult({
    this.sent = 0,
    this.rejected = const [],
    this.stillOffline = false,
  });

  bool get hasWork => sent > 0 || rejected.isNotEmpty;
}

/// حالة محاولة تصريف الصف، لتُعرض في البانر بدل أن تجري بصمت.
class OutboxSyncState {
  final bool running;

  /// آخر نتيجة بصياغة عربية تصل للمستخدم: كم أُرسل، أو أنها ما زالت منقطعة،
  /// أو سبب رفض الخادم. null قبل أول محاولة.
  final String? message;
  final DateTime? attemptedAt;

  const OutboxSyncState({this.running = false, this.message, this.attemptedAt});

  OutboxSyncState copyWith({
    bool? running,
    String? message,
    DateTime? attemptedAt,
  }) => OutboxSyncState(
    running: running ?? this.running,
    message: message ?? this.message,
    attemptedAt: attemptedAt ?? this.attemptedAt,
  );
}

/// صف الكتابات المعلّقة: يُخزَّن على الجهاز ويُعاد تشغيله عند عودة الشبكة.
class OutboxNotifier extends StateNotifier<List<PendingWrite>> {
  OutboxNotifier() : super(_fromCache());

  /// محاولة واحدة في المرة: التوقيت التلقائي والزر اليدوي وسطح الشاشة
  /// قد تُطلق كلها نفس التصريف، وإرسال الكتابة مرتين أسوأ من تأخيرها.
  bool _flushing = false;

  static List<PendingWrite> _fromCache() =>
      (LocalStore.outboxCache ?? const []).map(PendingWrite.fromJson).toList();

  Future<void> _persist() =>
      LocalStore.persistOutbox(state.map((w) => w.toJson()).toList());

  void enqueue({
    required String method,
    required String path,
    required String label,
    Map<String, dynamic> body = const {},
  }) {
    state = [
      ...state,
      PendingWrite(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        method: method.toUpperCase(),
        path: path,
        label: label,
        body: body,
        at: DateTime.now(),
      ),
    ];
    _persist();
  }

  void remove(String id) {
    state = state.where((w) => w.id != id).toList();
    _persist();
  }

  Future<void> clear() async {
    state = const [];
    await _persist();
  }

  /// يعيد تشغيل الصف بالترتيب. كتابات فشلت لشبكة منقطعة تبقى في الصف،
  /// ورفض الخادم لها (400/409) يُحذف ويصل سببه للمستخدم بصريح العبارة.
  Future<OutboxResult> flush() async {
    if (state.isEmpty || _flushing) return const OutboxResult();
    _flushing = true;
    try {
      return await _drain();
    } finally {
      _flushing = false;
    }
  }

  Future<OutboxResult> _drain() async {
    var sent = 0;
    final rejected = <String>[];
    var stillOffline = false;
    final remaining = <PendingWrite>[];

    for (var i = 0; i < state.length; i++) {
      final w = state[i];
      try {
        switch (w.method) {
          case 'PATCH':
            await ApiClient.patch(w.path, w.body);
          case 'DELETE':
            await ApiClient.delete(w.path);
          default:
            await ApiClient.post(w.path, w.body);
        }
        sent++;
      } on ApiException catch (e) {
        if (e.isNetwork) {
          // الشبكة ما زالت منقطعة: ما لم يُرسل يبقى في الصف بترتيبه.
          stillOffline = true;
          remaining.addAll(state.sublist(i));
          break;
        }
        rejected.add('${w.label}: ${e.message}');
      }
    }

    state = remaining;
    await _persist();
    return OutboxResult(
      sent: sent,
      rejected: rejected,
      stillOffline: stillOffline,
    );
  }
}

final outboxProvider =
    StateNotifierProvider<OutboxNotifier, List<PendingWrite>>(
      (ref) => OutboxNotifier(),
    );

final pendingWritesCountProvider = Provider<int>(
  (ref) => ref.watch(outboxProvider).length,
);

/// من يقرر متى يُصرَف الصف وبأي إيقاع.
///
/// كل شاشة وعدت المستخدم «ستُرسل عند عودة الشبكة» كانت كاذبة ما لم يستجب
/// هذا الكائن: التصريف يحدث عند عودة الاتصال الذي يكشفه فحص الصحة، وعند
/// رجوع التطبيق للأمام، وبالزرّ اليدوي — ومع انقطاع مستمر تتباعد المحاولات
/// بدل أن تُرهق شبكة لا تعمل.
class OutboxSyncNotifier extends StateNotifier<OutboxSyncState> {
  OutboxSyncNotifier(this._ref) : super(const OutboxSyncState());

  final Ref _ref;
  Timer? _retryTimer;

  /// عدد المحاولات التي وجدت الشبكة منقطعة، لضبط الموعد اللاحق.
  int _offlineStreak = 0;

  Future<void> sync() async {
    if (_ref.read(outboxProvider).isEmpty) return;
    if (state.running) return;
    state = state.copyWith(running: true);

    final result = await _ref.read(outboxProvider.notifier).flush();
    if (!mounted) return;

    final now = DateTime.now();
    if (result.stillOffline) {
      _offlineStreak++;
      state = state.copyWith(
        running: false,
        message: _offlineNote,
        attemptedAt: now,
      );
      _scheduleRetry();
      return;
    }
    _offlineStreak = 0;
    _retryTimer?.cancel();
    state = OutboxSyncState(
      running: false,
      message: _resultNote(result),
      attemptedAt: now,
    );
  }

  static const _offlineNote =
      'الشبكة ما زالت منقطعة — ستُعاد المحاولة تلقائياً عند عودة الاتصال.';

  String _resultNote(OutboxResult r) {
    final parts = <String>[];
    if (r.sent > 0) {
      parts.add(
        r.sent == 1
            ? 'أُرسلت الكتابة المعلّقة'
            : 'أُرسلت ${r.sent} كتابات معلّقة',
      );
    }
    if (r.rejected.isNotEmpty) {
      parts.add('رفضها الخادم: ${r.rejected.join(' • ')}');
    }
    return parts.isEmpty ? _offlineNote : parts.join(' — ');
  }

  /// المواعيد تتباعد مع كل انقطاع متتالٍ: 5 ثوانٍ ثم 10 ثم 20 حتى خمس دقائق،
  /// فلا استنزاف لبطارية ولا إرصاد لمنفذ شبكة ميت. المصدر هنا التصريف نفسه:
  /// فشل الكتابات هو ما يقرر الانقطاع، لا فحص جانبي قد يكون متصلاً بالفعل.
  void _scheduleRetry() {
    _retryTimer?.cancel();
    final seconds = 5 * (1 << (_offlineStreak - 1).clamp(0, 6));
    _retryTimer = Timer(Duration(seconds: seconds.clamp(5, 300)), () {
      if (!mounted) return;
      unawaited(sync());
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }
}

final outboxSyncProvider =
    StateNotifierProvider<OutboxSyncNotifier, OutboxSyncState>(
      (ref) => OutboxSyncNotifier(ref),
    );
