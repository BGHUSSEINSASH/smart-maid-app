import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../providers/booking_provider.dart';
import '../widgets/app_image.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import 'assistant_screen.dart';
import 'conversation_screen.dart';
import 'search_screen.dart';

/// المحادثات مربوطة بحجوزات المستخدم الفعلية: لا محادثات تجريبية ولا دعم
/// وهمي. أي حجز يفتح محادثة مع مقدّم الخدمة.
class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref
        .watch(myBookingsProvider)
        .where((b) => b.status != BookingStatus.cancelled)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('الرسائل')),
      body: SafeArea(
        child: Semantics(
          label: 'اسحب للتحديث',
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              final messenger = ScaffoldMessenger.of(context);
              // refreshBookings هي مسار التحميل الحقيقي: تعيد جلب الحجوزات
              // من الخادم وترجع ApiException.message عند الفشل — لا نبتلعها.
              final error = await refreshBookings(ref);
              if (error != null) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(error),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // آخر محادثة يجب أن تخرج كاملة فوق شريط التنقل.
              padding: EdgeInsets.fromLTRB(
                AppSpace.gutter,
                AppSpace.sm,
                AppSpace.gutter,
                MediaQuery.paddingOf(context).bottom +
                    AppTabMetrics.customerHeight,
              ),
              children: [
                Reveal(index: 0, child: const _AssistantTile()),
                const SizedBox(height: 16),
                if (bookings.isEmpty)
                  AppEmptyState(
                    revealIndex: 1,
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'لا توجد محادثات بعد',
                    subtitle: 'تُفتح المحادثة مع مقدّم الخدمة بعد إنشاء حجز',
                    primaryLabel: 'احجز خدمة',
                    onPrimary: () => AppNav.push(context, const SearchScreen()),
                  )
                else
                  ...bookings.indexed.map(
                    (e) => Reveal(
                      index: e.$1 + 1,
                      child: _BookingChatTile(booking: e.$2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingChatTile extends StatelessWidget {
  final BookingModel booking;
  const _BookingChatTile({required this.booking});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressableScale(
        onTap: () => AppNav.push(
          context,
          ConversationScreen(
            bookingId: booking.id,
            title: booking.workerName,
            avatarUrl: booking.workerImage,
          ),
        ),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              AppAvatar(
                url: booking.workerImage,
                radius: 26,
                label: booking.workerName,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.workerName,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${booking.service} • '
                      '${iraqiDayMonth(booking.date)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: context.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantTile extends StatelessWidget {
  const _AssistantTile();

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () => AppNav.push(context, const AssistantScreen()),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: context.heroSoftGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'المساعد',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    'يساعدك في اختيار الخدمة المناسبة',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, color: Colors.white70),
          ],
        ),
      ),
    );
  }
}
