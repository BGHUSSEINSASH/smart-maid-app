import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../data/repository.dart';
import '../providers/trust_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// سجل تدقيق الإجراءات الإدارية، مقروءاً من الخادم.
///
/// الخادم هو من يقيّد المسار بدور admin ويحفظ القيود في الذاكرة، فالشاشة
/// تعرض ما يرسله فقط ولا تصنع حالات ولا تصفّي محلياً.
class AdminAuditScreen extends ConsumerWidget {
  const AdminAuditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(auditEntriesProvider);
    final phase = state.error != null
        ? AsyncPhase.error
        : state.loading
        ? AsyncPhase.loading
        : state.records.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    Future<void> retry() => ref.read(auditEntriesProvider.notifier).refresh();

    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل التدقيق'),
        actions: [
          if (state.records.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(
                child: Text(
                  '${state.records.length} قيداً',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: retry,
          child: AsyncStateView(
            phase: phase,
            onRetry: retry,
            errorTitle: 'تعذّر تحميل السجل',
            emptyIcon: Icons.article_outlined,
            emptyTitle: 'لا إجراءات موثّقة بعد',
            emptySubtitle:
                'تُسجَّل هنا قرارات الإدارة: إيقاف المستخدمين وتفعيلهم، '
                'والتحقق من الهويات، وحالات النزاعات، وحركات الضمان والاسترجاع',
            child: _AuditList(records: state.records),
          ),
        ),
      ),
    );
  }
}

class _AuditList extends StatelessWidget {
  final List<AuditServerEntry> records;
  const _AuditList({required this.records});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => Reveal(
        index: i,
        child: _AuditTile(entry: records[i]),
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  final AuditServerEntry entry;
  const _AuditTile({required this.entry});

  static const Map<String, String> _actionLabels = {
    'block': 'إيقاف',
    'unlock': 'تفعيل',
    'delete': 'حذف',
    'done': 'موافقة',
    'cancel': 'رفض',
    'ticket': 'نزاع',
    'lock': 'حجز ضمان',
    'money': 'حركة مالية',
  };

  static Color _colorFor(String action) => switch (action) {
    'block' || 'cancel' || 'delete' => AppColors.error,
    'done' || 'unlock' || 'money' => AppColors.success,
    'ticket' || 'lock' => AppColors.warning,
    _ => AppColors.primary,
  };

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(entry.action);

    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(AppIcons.audit(entry.action), size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.description,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.45,
                    color: context.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_actionLabels[entry.action] ?? entry.action} • '
                  '${timeAgo(entry.timestamp)}',
                  style: TextStyle(fontSize: 11, color: context.mutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
