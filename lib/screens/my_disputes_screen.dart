import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../data/repository.dart';
import '../providers/trust_provider.dart';
import '../widgets/motion.dart';
import '../widgets/pro_components.dart';
import '../widgets/state_views.dart';

/// نزاعات المستخدم الحالي. الخادم هو الذي يحدد من يرى ماذا (المسار
/// `GET /disputes` يُرجع نزاعات المسجَّل فقط، وللمشرف الكل)، فهذه الشاشة
/// لا تصفّي شيئاً محلياً ولا تخترع حالات.
class MyDisputesScreen extends ConsumerWidget {
  const MyDisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(disputesProvider);
    final phase = state.error != null
        ? AsyncPhase.error
        : state.loading
        ? AsyncPhase.loading
        : state.records.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    Future<void> onRefresh() async {
      // refresh() يخزّن ApiException.message في state.error بدل رميها؛
      // السحب يعيد المحاولة ويعرض السبب إن فشل — بلا ابتلاع أخطاء.
      final messenger = ScaffoldMessenger.of(context);
      await ref.read(disputesProvider.notifier).refresh();
      final error = ref.read(disputesProvider).error;
      if (error != null) {
        messenger.showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('نزاعاتي')),
      body: SafeArea(
        child: Semantics(
          label: 'اسحب للتحديث',
          child: RefreshIndicator(
            color: AppColors.primary,
            // القوائم الفارغة والحالات الخطأ أيضاً تحتاج سحباً للتحديث،
            // لأن AppEmptyState وحالة الخطأ قابلتان للتمرير physics مضمون.
            onRefresh: onRefresh,
            child: AsyncStateView(
              phase: phase,
              errorTitle: 'تعذّر تحميل النزاعات',
              errorSubtitle:
                  state.error ?? 'تحقق من اتصالك بالإنترنت وحاول مجدداً',
              onRetry: () => ref.read(disputesProvider.notifier).refresh(),
              emptyIcon: Icons.gavel_rounded,
              emptyTitle: 'لا توجد نزاعات',
              emptySubtitle:
                  'يمكنك فتح نزاع من صفحة أي حجز مكتمل إذا لم تعجبك الخدمة',
              child: _DisputeList(records: state.records),
            ),
          ),
        ),
      ),
    );
  }
}

class _DisputeList extends StatelessWidget {
  final List<DisputeRecord> records;
  const _DisputeList({required this.records});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => Reveal(
        index: i,
        child: _DisputeCard(record: records[i]),
      ),
    );
  }
}

class _DisputeCard extends StatelessWidget {
  final DisputeRecord record;
  const _DisputeCard({required this.record});

  static const _statusStyles = {
    'open': ('مفتوح', AppColors.error, Icons.flag_rounded),
    'reviewing': (
      'قيد المراجعة',
      AppColors.warning,
      Icons.pending_actions_rounded,
    ),
    'resolved': ('محلول', AppColors.success, Icons.verified_rounded),
  };

  (String, Color, IconData) get _status {
    // حالة مجهولة من الخادم تُعرض كما هي بدل إلغائها أو نسبها لـ «مفتوح».
    final style = _statusStyles[record.status];
    if (style != null) return style;
    return (record.status, AppColors.muted, Icons.help_outline_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = _status;

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  record.subject.isEmpty ? 'نزاع بدون عنوان' : record.subject,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: context.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              StatusBadge(label: label, color: color, icon: icon),
            ],
          ),
          if (record.detail.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              record.detail,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: context.mutedText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Meta(
                icon: Icons.category_outlined,
                label: record.category.isEmpty ? 'غير مصنف' : record.category,
              ),
              _Meta(
                icon: Icons.schedule_rounded,
                label: timeAgo(record.createdAt),
              ),
              if (record.bookingId.isNotEmpty)
                _Meta(
                  icon: Icons.receipt_long_outlined,
                  label: 'حجز ${_shortId(record.bookingId)}',
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// معرّفات Mongo طويلة؛ يُعرض مختصرها فقط حتى لا يكسر الترويسة.
  static String _shortId(String id) =>
      id.length <= 8 ? id : '${id.substring(id.length - 6)}…';
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Meta({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.muted),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: context.mutedText)),
      ],
    );
  }
}
