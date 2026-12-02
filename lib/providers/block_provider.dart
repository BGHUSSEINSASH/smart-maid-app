import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/api/outbox.dart';

/// حساب حظره المستخدم — كما يعرّفه `GET /blocks`.
class BlockedUser {
  final String userId;
  final String name;
  final String role;
  final DateTime blockedAt;

  const BlockedUser({
    required this.userId,
    required this.name,
    required this.role,
    required this.blockedAt,
  });

  factory BlockedUser.fromJson(Map<String, dynamic> j) => BlockedUser(
    userId: j['userId']?.toString() ?? '',
    name: j['name']?.toString() ?? 'حساب محذوف',
    role: j['role']?.toString() ?? 'customer',
    blockedAt:
        DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
  );
}

class BlockState {
  final List<BlockedUser> list;
  final bool isLoading;
  final String? error;

  const BlockState({this.list = const [], this.isLoading = false, this.error});

  BlockState copyWith({
    List<BlockedUser>? list,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) => BlockState(
    list: list ?? this.list,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : (error ?? this.error),
  );
}

/// الحظر متبادل الاتجاه عملياً (يمنع الرسائل والحجوزة بين الطرفين)، ولذلك
/// يحتاج المستخدم قائمة صريحة يستطيع التراجع من خلالها — الخادم يوفر
/// `DELETE /blocks/:userId` لهذا الغرض.
class BlockNotifier extends StateNotifier<BlockState> {
  BlockNotifier(this._ref) : super(const BlockState());

  final Ref _ref;

  Future<String?> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await ApiClient.get('/blocks');
      final raw = res['blocked'];
      state = state.copyWith(
        isLoading: false,
        list: raw is List
            ? raw
                  .whereType<Map<String, dynamic>>()
                  .map(BlockedUser.fromJson)
                  .toList()
            : const [],
      );
      return null;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      return e.message;
    }
  }

  Future<String?> unblock(String userId) async {
    final target = state.list.where((b) => b.userId == userId).toList();
    state = state.copyWith(
      list: state.list.where((b) => b.userId != userId).toList(),
    );
    try {
      await ApiClient.delete('/blocks/$userId');
      return null;
    } on ApiException catch (e) {
      if (e.isNetwork) {
        // إعادة الكتابة للصف مع إرجاع العنصر للقائمة: الحظر ما زال سارياً
        // على الخادم حتى يُقبل الإلغاء.
        state = state.copyWith(list: [...state.list, ...target]);
        _ref
            .read(outboxProvider.notifier)
            .enqueue(
              method: 'DELETE',
              path: '/blocks/$userId',
              label: 'إلغاء حظر',
            );
        return 'أُضيف الإلغاء في قائمة الانتظار — يُرسل عند عودة الشبكة.';
      }
      state = state.copyWith(list: [...state.list, ...target]);
      return e.message;
    }
  }
}

final blockProvider = StateNotifierProvider<BlockNotifier, BlockState>(
  (ref) => BlockNotifier(ref),
);
