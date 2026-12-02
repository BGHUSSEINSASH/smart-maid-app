import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../core/ui/time_format.dart';
import '../providers/notifications_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  /// التحميل الحقيقي من الخادم (`load()` يعيد ApiException.message عند
  /// الفشل وnull عند النجاح)؛ الفشل يُعرض ولا يُبتلع أبداً.
  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(notificationsProvider.notifier).load();
    if (error != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('الإشعارات'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: notifier.markAllRead,
            child: const Text('قراءة الكل', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
      body: Semantics(
        label: 'اسحب للتحديث',
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => _refresh(context, ref),
          child: notifications.isEmpty
              ? AppEmptyState(
                  icon: Icons.notifications_rounded,
                  title: 'لا توجد إشعارات',
                  subtitle:
                      'تصلك هنا تنبيهات الحجوزات والدفعات والعروض الجديدة',
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: notifications.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final n = notifications[i];
                    return Reveal(
                      index: i,
                      child: Semantics(
                        button: true,
                        label: n.read ? n.title : '${n.title} — غير مقروء',
                        child: PressableScale(
                          onTap: () => notifier.markRead(n.id),
                          child: AnimatedContainer(
                            duration: context.dur(
                              const Duration(milliseconds: 200),
                            ),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: n.read
                                  ? AppColors.surface
                                  : AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: n.read
                                    ? AppColors.stroke
                                    : AppColors.primary.withAlpha(80),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: n.read
                                        ? AppColors.bg
                                        : AppColors.primary.withAlpha(30),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      AppIcons.notification(n.icon),
                                      size: 20,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              n.title,
                                              style: TextStyle(
                                                color: AppColors.ink,
                                                fontWeight: n.read
                                                    ? FontWeight.w600
                                                    : FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          if (!n.read)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: AppColors.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        n.body,
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        timeAgo(n.time),
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
