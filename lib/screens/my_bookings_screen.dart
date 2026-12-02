import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/ui/time_format.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../widgets/motion.dart';
import '../widgets/app_sheet.dart';
import '../widgets/state_views.dart';
import '../widgets/app_image.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/loyalty_provider.dart';
import '../providers/review_provider.dart';
import 'invoice_screen.dart';
import 'payment_screen.dart';
import 'booking_detail_screen.dart';
import '../core/nav/app_nav.dart';

class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen> {
  /// آخر فشل لتحديث الحجوزات. الكاش المحلي يبقى معروضاً (هذا قصد العمل دون
  /// اتصال)، لكن بلا هذه الرسالة كانت القائمة المحفوظة تُقرأ كأنها الحالة
  /// الحالية عند الخادم.
  String? _syncError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final error = await refreshBookings(ref);
    if (!mounted) return;
    setState(() => _syncError = error);
  }

  @override
  Widget build(BuildContext context) {
    final bookings = ref.watch(myBookingsProvider);
    final upcoming = bookings
        .where(
          (b) =>
              b.status == BookingStatus.pending ||
              b.status == BookingStatus.confirmed ||
              b.status == BookingStatus.inProgress,
        )
        .toList();
    final completed = bookings
        .where((b) => b.status == BookingStatus.completed)
        .toList();
    final cancelled = bookings
        .where((b) => b.status == BookingStatus.cancelled)
        .toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('حجوزاتي'),
          bottom: TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.muted,
            indicatorColor: AppColors.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: 'القادمة (${upcoming.length})'),
              Tab(text: 'المكتملة (${completed.length})'),
              Tab(text: 'الملغاة (${cancelled.length})'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_syncError != null)
              _StaleNote(error: _syncError!, onRetry: _refresh),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _refresh,
                child: TabBarView(
                  children: [
                    _List(bookings: upcoming, tab: _TabMode.upcoming),
                    _List(bookings: completed, tab: _TabMode.completed),
                    _List(bookings: cancelled, tab: _TabMode.cancelled),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TabMode { upcoming, completed, cancelled }

class _List extends ConsumerWidget {
  final List<BookingModel> bookings;
  final _TabMode tab;
  const _List({required this.bookings, required this.tab});

  Future<void> _cancel(BuildContext context, WidgetRef ref, BookingModel b) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحجز؟'),
        content: Text(
          'هل تريد إلغاء حجزك مع ${b.workerName}؟ الإلغاء مجاني حتى 24 ساعة قبل الموعد، ولا يمكن التراجع.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'نعم، إلغاء',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // الإلغاء يُسجَّل على الخادم ليصل للعاملة ويُطبَّق شرط الـ 24 ساعة.
    try {
      await ApiClient.patch('/bookings/${b.id}/cancel', {});
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.statusCode == 409
                ? 'الإلغاء المجاني متاح حتى 24 ساعة قبل الموعد. الإلغاء الأقرب يحتاج مراجعة الدعم.'
                : e.message,
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    ref.read(myBookingsProvider.notifier).cancelBooking(b.id);
    // إعادة جلب الحجوزات من الخادم بعد الإلغاء.
    await refreshBookings(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إلغاء الحجز ✅'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _review(BuildContext context, WidgetRef ref, BookingModel b) {
    double rating = 5;
    bool sending = false;
    String? sheetError;
    final ctrl = TextEditingController();
    showAppSheet<void>(
      context: context,
      title: 'قيّم الخدمة',
      subtitle: b.workerName,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    tooltip: 'النجم ${i + 1}',
                    iconSize: 38,
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.warning,
                    ),
                    onPressed: () =>
                        setSheet(() => rating = (i + 1).toDouble()),
                  );
                }),
              ),
            ),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'شاركنا تجربتك...'),
            ),
            if (sheetError != null) ...[
              const SizedBox(height: 8),
              Text(
                sheetError!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: sending
                    ? null
                    : () async {
                        final comment = ctrl.text.trim();
                        setSheet(() {
                          sending = true;
                          sheetError = null;
                        });
                        Haptics.light();
                        final error = await ref
                            .read(reviewsProvider.notifier)
                            .submit(
                              bookingId: b.id,
                              workerId: b.workerId,
                              rating: rating,
                              comment: comment,
                            );
                        if (!ctx.mounted) return;
                        if (error != null) {
                          setSheet(() {
                            sending = false;
                            sheetError = error;
                          });
                          return;
                        }
                        // الخادم أضاف 10 نقاط لهذا التقييم.
                        ref.invalidate(loyaltyProvider);
                        Haptics.success();
                        Navigator.pop(ctx);
                      },
                child: sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('إرسال التقييم'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    if (bookings.isEmpty) {
      final (title, hint) = switch (tab) {
        _TabMode.upcoming => (
          'لا توجد حجوزات قادمة',
          'احجز خدمة من الرئيسية وستظهر تفاصيلها هنا',
        ),
        _TabMode.completed => (
          'لا توجد حجوزات مكتملة',
          'تنتقل الحجوزات إلى هذه القائمة بعد انتهاء الخدمة',
        ),
        _TabMode.cancelled => (
          'لا توجد حجوزات ملغاة',
          'لم تلغِ أي حجز حتى الآن',
        ),
      };
      return AppEmptyState(
        icon: Icons.event_busy_rounded,
        title: title,
        subtitle: hint,
      );
    }
    return ListView.separated(
      // آخر حجز يجب أن يخرج كاملاً فوق شريط التنقل: المحتوى يمتد خلفه.
      padding: EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.gutter,
        AppSpace.gutter,
        MediaQuery.paddingOf(context).bottom + AppTabMetrics.customerHeight,
      ),
      itemCount: bookings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final b = bookings[i];
        final statusMeta = switch (b.status) {
          BookingStatus.pending => ('بانتظار التأكيد', AppColors.warning),
          BookingStatus.confirmed => ('مؤكد', AppColors.primary),
          BookingStatus.inProgress => ('جارٍ الآن', AppColors.accent),
          BookingStatus.completed => ('مكتمل', AppColors.success),
          BookingStatus.cancelled => ('ملغى', AppColors.error),
        };
        return Reveal(
          index: i,
          child: PressableScale(
            onTap: () => AppNav.push(context, BookingDetailScreen(booking: b)),
            child: SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      AppAvatar(
                        url: b.workerImage,
                        radius: 24,
                        label: b.workerName,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.workerName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              b.service,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusMeta.$2.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusMeta.$1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusMeta.$2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        size: 15,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        iraqiWeekdayDayMonth(b.date),
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(width: 14),
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(b.timeSlot, style: const TextStyle(fontSize: 12)),
                      const Spacer(),
                      Text(
                        currency.format(b.total),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  if (tab != _TabMode.cancelled) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (tab == _TabMode.upcoming &&
                            b.paymentStatus == PaymentStatus.unpaid)
                          _ActionBtn(
                            // لا دفع داخل التطبيق في هذا الإصدار: الزر يشرح
                            // وينقل للفاتورة، لا يغيّر حالة المال.
                            label: 'تفاصيل الدفع',
                            filled: true,
                            onTap: () => AppNav.push(
                              context,
                              PaymentScreen(bookingId: b.id),
                            ),
                          ),
                        if (tab == _TabMode.upcoming)
                          _ActionBtn(
                            label: 'الفاتورة',
                            onTap: () => AppNav.push(
                              context,
                              InvoiceScreen(bookingId: b.id),
                            ),
                          ),
                        if (tab == _TabMode.completed)
                          _ActionBtn(
                            label: 'قيّم الخدمة',
                            filled: true,
                            onTap: () => _review(context, ref, b),
                          ),
                        const Spacer(),
                        if (tab == _TabMode.upcoming)
                          GestureDetector(
                            onTap: () => _cancel(context, ref, b),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Text(
                                'إلغاء الحجز',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _ActionBtn({
    required this.label,
    required this.onTap,
    this.filled = false,
  });
  @override
  Widget build(BuildContext context) {
    return filled
        ? SizedBox(
            height: 36,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 36),
              ),
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
          )
        : SizedBox(
            height: 36,
            child: OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 36),
              ),
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
          );
  }
}

/// شريط صدق عند فشل التحديث: القائمة المعروضة محفوظة على الجهاز، لا هي
/// حالة الخادم الآن. زرّ إعادة المحاولة هنا هو نفس السحب للتحديث.
class _StaleNote extends StatelessWidget {
  final String error;
  final Future<void> Function() onRetry;
  const _StaleNote({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warning.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 16,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'هذه الحجوزات من آخر حفظ على جهازك — $error',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.6,
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
            ),
            PressableScale(
              onTap: onRetry,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: const Text(
                  'إعادة المحاولة',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
