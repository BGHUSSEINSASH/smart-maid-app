import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String icon; // AppIcons.notification key
  final DateTime time;
  bool read;

  /// إشعار وصل من الخادم مقابل حدث محني مؤقت من حلقة الأحداث داخل التطبيق.
  /// المحلي لا يُرسل إلى `/notifications/:id/read` لأنه غير موجود هناك.
  final bool isLocal;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.icon,
    required this.time,
    this.read = false,
    this.isLocal = false,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        icon: json['icon']?.toString() ?? 'booking',
        time:
            DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
        read: json['read'] == true,
      );
}

/// إشعارات حقيقية من `/notifications` — ما عدا ذلك لا يُعرض كإشعار.
class NotificationsNotifier extends StateNotifier<List<AppNotification>> {
  NotificationsNotifier() : super(const []);

  /// أحداث هذا الجلسة من حلقة الأحداث؛ تُدمج مع الخادم عند كل تحميل.
  final List<AppNotification> _busEvents = [];

  bool isLoading = false;

  Future<String?> load() async {
    isLoading = true;
    try {
      final res = await ApiClient.get('/notifications');
      final list = (res['notifications'] as List?) ?? const [];
      final server = list
          .whereType<Map<String, dynamic>>()
          .map(AppNotification.fromJson)
          .toList();
      state = [..._busEvents, ...server];
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      isLoading = false;
    }
  }

  /// حدث محلي من حلقة الأحداث: يُوسم كمحلي هنا مباشرة، فلا يُرسَل لاحقاً
  /// إلى `/notifications/:id/read` معرّفٌ لا يعرفه الخادم.
  void addNotification(AppNotification n) {
    final local = AppNotification(
      id: n.id,
      title: n.title,
      body: n.body,
      icon: n.icon,
      time: n.time,
      read: n.read,
      isLocal: true,
    );
    _busEvents.insert(0, local);
    state = [local, ...state];
  }

  /// تعليم إشعار كمقروء على الخادم ثم في الواجهة. الفشل يرجع بالحالة
  /// كما كانت ويوصل رسالة الخادم.
  Future<String?> markRead(String id) async {
    final target = state.where((n) => n.id == id).firstOrNull;
    if (target == null) return null;
    if (target.isLocal) {
      target.read = true;
      state = List.of(state);
      return null;
    }
    final wasRead = target.read;
    target.read = true;
    state = List.of(state);
    try {
      await ApiClient.post('/notifications/$id/read', const {});
      return null;
    } on ApiException catch (e) {
      target.read = wasRead;
      state = List.of(state);
      return e.message;
    }
  }

  Future<String?> markAllRead() async {
    final unreadServer = state.where((n) => !n.read && !n.isLocal).toList();
    for (final n in state) {
      n.read = true;
    }
    state = List.of(state);
    if (unreadServer.isEmpty) return null;
    try {
      await ApiClient.post('/notifications/read-all', const {});
      return null;
    } on ApiException catch (e) {
      for (final n in unreadServer) {
        n.read = false;
      }
      state = List.of(state);
      return e.message;
    }
  }

  int get unreadCount => state.where((n) => !n.read).length;
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, List<AppNotification>>(
      (ref) => NotificationsNotifier(),
    );

final unreadCountProvider = Provider<int>((ref) {
  return ref.watch(notificationsProvider).where((n) => !n.read).length;
});
