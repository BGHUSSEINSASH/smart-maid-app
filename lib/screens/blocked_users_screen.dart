import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/domain/app_role.dart';
import '../providers/block_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// قائمة «من حظرته؟»: كل ما يحتاجه مستخدم لإدارة حدود تواصله، مع إمكانية
/// التراجع التي يوفرها الخادم عبر `DELETE /blocks/:userId`.
class BlockedUsersScreen extends ConsumerStatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  ConsumerState<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends ConsumerState<BlockedUsersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() => ref.read(blockProvider.notifier).load();

  Future<void> _unblock(BlockedUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحظر'),
        content: Text(
          'إعادة التواصل مع ${user.name} تعني استئناف الرسائل والحجوزات '
          'بينكما. هل تريد المتابعة؟',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إبقاء الحظر'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إلغاء الحظر'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    Haptics.medium();
    final notice = await ref.read(blockProvider.notifier).unblock(user.userId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          notice ?? 'أُلغي حظر ${user.name} — يمكنكما التواصل من جديد',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(blockProvider);
    final phase = state.error != null && state.list.isEmpty
        ? AsyncPhase.error
        : state.isLoading && state.list.isEmpty
        ? AsyncPhase.loading
        : state.list.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    return Scaffold(
      appBar: AppBar(title: const Text('من حظرته؟')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: AsyncStateView(
          phase: phase,
          onRetry: _load,
          errorTitle: 'تعذر جلب قائمة الحظر',
          errorSubtitle: state.error ?? 'تحقق من الاتصال وأعد المحاولة',
          emptyIcon: Icons.shield_outlined,
          emptyTitle: 'لا أحد محظوراً',
          emptySubtitle:
              'يمكنك حظر أي مستخدم من داخل المحادثة معه؛ تظهر الأسماء هنا '
              'ويمكنك إلغاء الحظر في أي وقت.',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              const _HintCard(),
              const SizedBox(height: 14),
              for (var i = 0; i < state.list.length; i++)
                Reveal(
                  index: i,
                  child: _BlockedCard(
                    user: state.list[i],
                    onUnblock: () => _unblock(state.list[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// سطر تمهيدي يشرح الأثر بالضبط، بلا مبالغة ولا نص قانوني طويل.
class _HintCard extends StatelessWidget {
  const _HintCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'الحظر يوقف الرسائل والحجوزات بينك وبين هذا الحساب في الاتجاهين. '
              'إلغاؤه يعيد التواصل فوراً.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: context.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedCard extends StatelessWidget {
  final BlockedUser user;
  final VoidCallback onUnblock;

  const _BlockedCard({required this.user, required this.onUnblock});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.block_rounded,
              size: 20,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${appRoleFromBackend(user.role).arabicLabel} • '
                  '${iraqiDayMonthYear(user.blockedAt)}',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onUnblock,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text(
              'إلغاء الحظر',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
