import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/api/outbox.dart';
import '../data/models.dart';

/// تقييمات حقيقية فقط — تُحمَّل من الخادم لكل عاملة، وتبدأ فارغة.
class ReviewsNotifier extends StateNotifier<Map<String, List<ReviewModel>>> {
  final Ref _ref;
  ReviewsNotifier(this._ref) : super(const {});

  List<ReviewModel> forWorker(String workerId) => state[workerId] ?? const [];

  double averageFor(String workerId) {
    final list = forWorker(workerId);
    if (list.isEmpty) return 0;
    return list.fold(0.0, (s, r) => s + r.rating) / list.length;
  }

  Future<String?> load(String workerId) async {
    try {
      final res = await ApiClient.get('/reviews/worker/$workerId');
      final list = (res['reviews'] as List?) ?? const [];
      final parsed = list.whereType<Map<String, dynamic>>().map((json) {
        return ReviewModel(
          id: json['id']?.toString() ?? '',
          reviewerName: '',
          reviewerImage: '',
          rating: (json['rating'] as num?)?.toDouble() ?? 0,
          comment: json['comment']?.toString() ?? '',
          date:
              DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
              DateTime.now(),
        );
      }).toList();
      state = {...state, workerId: parsed};
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// إرسال التقييم إلى الخادم. التقييم لا يُعرض قبل أن يقبله الخادم:
  /// `POST /reviews` يفرض أن يكون الحجز مكتمل ومرة واحدة فقط.
  ///
  /// يرجع null عند النجاح، أو رسالة تُعرض للمستخدم كما هي. عند انقطاع
  /// الشبكة يُصفَّف الإرسال في [outboxProvider] وتُقال الحقيقة للمستخدم.
  Future<String?> submit({
    required String bookingId,
    required String workerId,
    required double rating,
    required String comment,
  }) async {
    final body = {
      'bookingId': bookingId,
      'rating': rating.round(),
      'comment': comment,
    };
    try {
      await ApiClient.post('/reviews', body);
    } on ApiException catch (e) {
      if (e.isNetwork) {
        _ref
            .read(outboxProvider.notifier)
            .enqueue(
              method: 'POST',
              path: '/reviews',
              label: 'تقييم خدمة',
              body: body,
            );
        return 'حُفظ التقييم على جهازك وسيُرسل عند عودة الشبكة.';
      }
      return e.message;
    }
    await load(workerId);
    return null;
  }
}

final reviewsProvider =
    StateNotifierProvider<ReviewsNotifier, Map<String, List<ReviewModel>>>(
      (ref) => ReviewsNotifier(ref),
    );

final reviewsCountProvider = Provider<int>((ref) {
  return ref
      .watch(reviewsProvider)
      .values
      .fold(0, (sum, list) => sum + list.length);
});
