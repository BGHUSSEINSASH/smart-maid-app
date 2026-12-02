import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../providers/currency_provider.dart';
import '../providers/worker_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// الطلبات الواردة للعاملة — تُقرأ من الخادم وتتغير حالته هناك.
class WorkerRequestsScreen extends ConsumerStatefulWidget {
  const WorkerRequestsScreen({super.key});

  @override
  ConsumerState<WorkerRequestsScreen> createState() =>
      _WorkerRequestsScreenState();
}

class _WorkerRequestsScreenState extends ConsumerState<WorkerRequestsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(workerProvider.notifier).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workerProvider);
    final currency = ref.watch(currencyProvider);
    final pending = state.incoming
        .where((b) => b.status == BookingStatus.pending)
        .toList();

    final phase = state.error != null
        ? AsyncPhase.error
        : state.loading
        ? AsyncPhase.loading
        : pending.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    Future<void> retry() => ref.read(workerProvider.notifier).load();

    return Scaffold(
      appBar: AppBar(title: Text('الطلبات الواردة (${pending.length})')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: retry,
          child: AsyncStateView(
            phase: phase,
            onRetry: retry,
            errorTitle: 'تعذّر تحميل الطلبات',
            emptyIcon: Icons.mark_email_read_rounded,
            emptyTitle: 'لا طلبات معلّقة حالياً',
            emptySubtitle: 'الطلبات التي يرسلها العملاء تظهر هنا',
            child: _RequestList(requests: pending, currency: currency),
          ),
        ),
      ),
    );
  }
}

class _RequestList extends ConsumerWidget {
  final List<BookingModel> requests;
  final AppCurrency currency;
  const _RequestList({required this.requests, required this.currency});

  /// القبول والرفض يُرسلان للخادم أولاً؛ لا تُعدّل الواجهة محلياً قبل
  /// معرفة النتيجة، وإلا عرضنا حالة لا يقرّها مصدر الحقيقة.
  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    BookingModel b,
    String status,
  ) async {
    final error = await ref
        .read(workerProvider.notifier)
        .setStatus(b.id, status);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? (status == 'accepted' ? 'تم قبول الطلب' : 'تم رفض الطلب'),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error == null ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      // آخر طلب يخرج كاملاً فوق شريط التنقل: المحتوى يمتد خلفه.
      padding: EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.gutter,
        AppSpace.gutter,
        MediaQuery.paddingOf(context).bottom + AppTabMetrics.workerHeight,
      ),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final b = requests[i];
        return Reveal(
          index: i,
          child: _RequestCard(
            booking: b,
            currency: currency,
            onAccept: () => _decide(context, ref, b, 'accepted'),
            onReject: () => _decide(context, ref, b, 'rejected'),
          ),
        );
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  final BookingModel booking;
  final AppCurrency currency;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _RequestCard({
    required this.booking,
    required this.currency,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.person_rounded,
                  size: 22,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.service,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${iraqiWeekdayDayMonth(booking.date)} • ${booking.timeSlot}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.mutedText,
                      ),
                    ),
                    if (booking.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        booking.notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: context.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                currency.format(booking.total),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.success,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('رفض'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onAccept,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('قبول'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
