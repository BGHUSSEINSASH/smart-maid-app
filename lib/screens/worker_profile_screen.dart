import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../widgets/app_image.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../data/models.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/review_provider.dart';
import '../providers/recommendations_provider.dart';
import 'booking_screen.dart';

class WorkerProfileScreen extends ConsumerStatefulWidget {
  final WorkerModel worker;
  const WorkerProfileScreen({super.key, required this.worker});

  @override
  ConsumerState<WorkerProfileScreen> createState() =>
      _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends ConsumerState<WorkerProfileScreen> {
  void _openBooking() {
    ref.read(bookingFlowProvider.notifier).reset();
    ref.read(bookingFlowProvider.notifier).selectWorker(widget.worker);
    Haptics.light();
    AppNav.pushSlide(context, const BookingScreen());
  }

  void _openChat() {
    // لا محادثة قبل الحجز: الخادم يفتح المحادثة ضمن الحجز فقط.
    Haptics.light();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('تُفتح المحادثة مع العاملة بعد إنشاء حجز.'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// بلاغ عن تقييم — يُراجع إدارياً خلال 24 ساعة (Apple 1.2).
  Future<void> _reportReview(ReviewModel r) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الإبلاغ عن التقييم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('ما سبب البلاغ؟', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                  hintText: 'مثال: محتوى مخالف أو غير لائق'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال البلاغ')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiClient.post('/reviews/${r.id}/report', {
        'reason': reasonCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم إرسال البلاغ ✅ — سيراجعه فريقنا خلال 24 ساعة'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذّر إرسال البلاغ: ${e.message}'),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final favorites = ref.watch(favoritesProvider);
    ref.watch(reviewsProvider);
    final reviews = ref.read(reviewsProvider.notifier);
    final workerReviews = reviews.forWorker(widget.worker.id);
    final isFav = favorites.contains(widget.worker.id);
    final isAvailable = widget.worker.isAvailable;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.surfaceDark : Colors.white;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(url: widget.worker.imageUrl, height: 280),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Colors.black54, Colors.transparent],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(
                  backgroundColor: Colors.black38,
                  child: IconButton(
                    icon: Icon(isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: isFav ? AppColors.error : Colors.white, size: 20),
                    onPressed: () {
                      ref
                          .read(favoritesProvider.notifier)
                          .toggle(widget.worker.id);
                    },
                  ),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(widget.worker.name,
                                  style: const TextStyle(
                                      fontSize: 22, fontWeight: FontWeight.w800)),
                            ),
                            StatusPill(
                              label: isAvailable ? 'متاحة الآن' : 'مشغولة',
                              color:
                                  isAvailable ? AppColors.success : AppColors.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${widget.worker.category} • ${widget.worker.location}',
                            style: const TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _Stat(icon: Icons.star_rounded, value: '${widget.worker.rating}', label: 'التقييم', color: AppColors.warning),
                            _Stat(icon: Icons.work_history_rounded, value: '${widget.worker.jobsCompleted}', label: 'مهمة مكتملة', color: AppColors.primary),
                            _Stat(icon: Icons.schedule_rounded, value: '\$${widget.worker.hourlyRate}', label: 'للساعة', color: AppColors.success),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text('نبذة',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(widget.worker.about,
                            style: TextStyle(
                                fontSize: 13.5,
                                height: 1.7,
                                color: isDark ? Colors.white70 : AppColors.muted)),
                        const SizedBox(height: 18),
                        const Text('المهارات',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: widget.worker.skills
                              .map((s) => Chip(
                                    avatar: const Icon(Icons.check_circle_rounded,
                                        size: 15, color: AppColors.primary),
                                    label: Text(s,
                                        style: const TextStyle(fontSize: 12)),
                                    visualDensity: VisualDensity.compact,
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('التقييمات (${workerReviews.length})',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800)),
                            if (reviews.averageFor(widget.worker.id) > 0)
                              Row(children: [
                                const Icon(Icons.star_rounded,
                                    size: 17, color: AppColors.warning),
                                Text(
                                  reviews.averageFor(widget.worker.id).toStringAsFixed(1),
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ]),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (workerReviews.isEmpty)
                          Text('لا توجد تقييمات بعد',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.white54 : AppColors.textHint)),
                        ...workerReviews.map((r) => Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: GestureDetector(
                                // ضغطة مطوّلة = بلاغ عن التقييم (Apple 1.2).
                                onLongPress: () => _reportReview(r),
                                child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppAvatar(
                                      url: r.reviewerImage,
                                      radius: 19,
                                      label: r.reviewerName),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(r.reviewerName,
                                                  style: const TextStyle(
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 13)),
                                            ),
                                            Icon(Icons.star_rounded,
                                                size: 14, color: AppColors.warning),
                                            Text('${r.rating}',
                                                style: const TextStyle(fontSize: 12)),
                                          ],
                                        ),
                                        Text(r.comment,
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: isDark
                                                    ? Colors.white60
                                                    : AppColors.muted,
                                                height: 1.5)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Similar workers section
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                final similar = getSimilarWorkers(widget.worker);
                if (similar.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('عاملات مشابهات',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 90,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: similar.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, i) {
                            final w = similar[i];
                            return GestureDetector(
                              onTap: () => Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          WorkerProfileScreen(worker: w))),
                              child: Container(
                                width: 80,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: context.stroke),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundImage: NetworkImage(w.imageUrl),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(w.name.split(' ').first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700)),
                                    Text('\$${w.hourlyRate}/س',
                                        style: const TextStyle(
                                            fontSize: 9,
                                            color: AppColors.primary)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.stroke),
          ),
          child: Row(
            children: [
              IconButton.outlined(
                onPressed: _openChat,
                icon: const Icon(Icons.chat_bubble_outline_rounded,
                    color: AppColors.primary),
              ),
              const SizedBox(width: 6),
              Text(
                '${currency.format(widget.worker.hourlyRate)}/ساعة',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const Spacer(),
              SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size(110, 46),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: _openBooking,
                  icon: const Icon(Icons.event_available_rounded, size: 18),
                  label: const Text('احجز الآن'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const StatusPill({super.key, required this.label, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 4),
            Text(value,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            Text(label,
                style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}


