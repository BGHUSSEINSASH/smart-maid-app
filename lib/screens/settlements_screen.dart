import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../data/repository.dart';
import '../providers/currency_provider.dart';
import '../providers/trust_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// أرباح العاملة وتسوياتها الشهرية.
///
/// كان فشل الطلب يُبتلع سابقاً ويظهر كـ«لا توجد تسويات بعد»؛ الآن تُعرض رسالة
/// الخادم مع زر إعادة المحاولة، لأن تعذّر التحميل ليس فراغاً في البيانات.
class SettlementsScreen extends ConsumerWidget {
  const SettlementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settlementsProvider);
    // عملة العرض من currencyProvider وحدها؛ كان هذا الخط يعرض الأرباح
    // بـ locale:'en' وعلامة $ حتى لو اختار المستخدم الدينار.
    final currency = ref.watch(currencyProvider);
    String fmt(double usd) => currency.format(usd);

    final phase = state.error != null
        ? AsyncPhase.error
        : state.loading
        ? AsyncPhase.loading
        : state.records.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    Future<void> retry() => ref.read(settlementsProvider.notifier).refresh();

    return Scaffold(
      appBar: AppBar(title: const Text('أرباحي ومستحقاتي')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: retry,
          child: AsyncStateView(
            phase: phase,
            onRetry: retry,
            errorTitle: 'تعذّر تحميل الأرباح',
            emptyIcon: Icons.payments_outlined,
            emptyTitle: 'لا توجد تسويات بعد',
            emptySubtitle:
                'ستظهر أرباحك هنا بعد إتمام أول مهامك واكتمال التسوية الشهرية',
            child: _SettlementBody(records: state.records, fmt: fmt),
          ),
        ),
      ),
    );
  }
}

class _SettlementBody extends StatelessWidget {
  final List<SettlementRecord> records;
  final String Function(double) fmt;
  const _SettlementBody({required this.records, required this.fmt});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Reveal(
          index: 0,
          child: _SummaryCard(records: records, fmt: fmt),
        ),
        const SizedBox(height: 16),
        Text(
          'التسويات الشهرية',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < records.length; i++)
          Reveal(
            index: i + 1,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SettlementTile(record: records[i], fmt: fmt),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final List<SettlementRecord> records;
  final String Function(double) fmt;
  const _SummaryCard({required this.records, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final totalNet = records.fold<double>(0, (s, r) => s + r.netPayout);
    final totalJobs = records.fold<int>(0, (s, r) => s + r.bookingsCount);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'صافي المستحقات (كل الفترات)',
            style: TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          Text(
            fmt(totalNet),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(label: '${records.length} فترات تسوية'),
              _Chip(label: '$totalJobs مهمة مكتملة'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SettlementTile extends StatelessWidget {
  final SettlementRecord record;
  final String Function(double) fmt;
  const _SettlementTile({required this.record, required this.fmt});

  String get _monthLabel => iraqiMonthPeriod(record.month);

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      // الكشف التفصيلي للشهر، بمسار الراوتر نفسه الذي يقيّده بالخادم.
      onTap: () => context.push('/settlements/${record.month}'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _monthLabel,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: context.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.bookingsCount} مهمة • عمولة المنصة ${fmt(record.platformFee)}',
                  style: TextStyle(fontSize: 11, color: context.mutedText),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmt(record.netPayout),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: record.settled
                      ? AppColors.success.withValues(alpha: 0.12)
                      : AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  record.settled ? 'مسدّدة' : 'قيد التحضير',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: record.settled
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ),
              ),
              // نغمة أن الصف يفتح كشفاً مفصلاً، بنفس السهم المستعمل في FAQ.
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 16,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
