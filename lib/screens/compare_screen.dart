import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../providers/currency_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/booking_provider.dart';
import '../widgets/app_image.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import 'booking_screen.dart';
import '../core/nav/app_nav.dart';

class CompareScreen extends ConsumerStatefulWidget {
  final String? worker1Id;
  final String? worker2Id;
  const CompareScreen({super.key, this.worker1Id, this.worker2Id});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  WorkerModel? _w1;
  WorkerModel? _w2;

  @override
  void initState() {
    super.initState();
    _w1 = widget.worker1Id == null ? null : Catalog.byId(widget.worker1Id!);
    _w2 = widget.worker2Id == null ? null : Catalog.byId(widget.worker2Id!);
  }

  /// من تُختار منه: كتالوج العاملات على الخادم. لا اختيار تلقائي لعمالتين
  /// عشوائيتين عند الفتح — مقارنة لم يطلبها المستخدم ادّعاء بلا معنى.
  List<WorkerModel> get _pool => [
    ...Catalog.workers,
    ...Catalog.companyWorkers,
  ];

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesProvider);
    final currency = ref.watch(currencyProvider);

    if (_pool.length < 2) {
      return Scaffold(
        appBar: AppBar(title: const Text('مقارنة العاملات')),
        body: const AsyncStateView(
          phase: AsyncPhase.empty,
          emptyIcon: Icons.people_alt_rounded,
          emptyTitle: 'لا توجد عاملات للمقارنة',
          emptySubtitle: 'دليل العاملات فارغ حالياً.',
        ),
      );
    }

    final ready = _w1 != null && _w2 != null;

    final rows = ready ? _comparisonRows(currency) : const <Widget>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مقارنة العاملات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz_rounded),
            tooltip: 'تبديل',
            onPressed: () => setState(() {
              final tmp = _w1;
              _w1 = _w2;
              _w2 = tmp;
            }),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Reveal(index: 0, child: _pickers()),
          const SizedBox(height: 18),
          if (!ready)
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    Icons.compare_arrows_rounded,
                    size: 22,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'اختر عاملتين من القائمة أعلاه لعرض الفروق بينهما.',
                      style: TextStyle(fontSize: 13, color: context.mutedText),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            // Header row with avatars
            Reveal(
              index: 1,
              child: Row(
                children: [
                  Expanded(child: _workerHeader(_w1!, favorites)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(
                      Icons.compare_arrows_rounded,
                      size: 28,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(child: _workerHeader(_w2!, favorites)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Comparison rows
            ...rows.indexed.map((e) => Reveal(index: e.$1 + 2, child: e.$2)),

            // Skills comparison
            const SizedBox(height: 20),
            Reveal(
              index: rows.length + 2,
              child: SurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'المهارات',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _skillsList(_w1!.skills)),
                        const SizedBox(width: 12),
                        Expanded(child: _skillsList(_w2!.skills)),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      ref.read(bookingFlowProvider.notifier).selectWorker(_w1!);
                      AppNav.push(context, const BookingScreen());
                    },
                    icon: const Icon(Icons.book_online_rounded, size: 18),
                    label: Text('احجز ${_w1!.name.split(' ').first}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      ref.read(bookingFlowProvider.notifier).selectWorker(_w2!);
                      AppNav.push(context, const BookingScreen());
                    },
                    icon: const Icon(Icons.book_online_rounded, size: 18),
                    label: Text('احجز ${_w2!.name.split(' ').first}'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _comparisonRows(AppCurrency currency) {
    final a = _w1!;
    final b = _w2!;
    return [
      _CompareRow(
        label: 'التقييم',
        w1: '${a.rating}',
        w2: '${b.rating}',
        w1Better: a.rating > b.rating,
      ),
      _CompareRow(
        label: 'عدد المهام',
        w1: '${a.jobsCompleted}',
        w2: '${b.jobsCompleted}',
        w1Better: a.jobsCompleted > b.jobsCompleted,
      ),
      _CompareRow(
        label: 'التقييمات',
        w1: '${a.reviewCount}',
        w2: '${b.reviewCount}',
        w1Better: a.reviewCount > b.reviewCount,
      ),
      _CompareRow(
        label: 'السعر/ساعة',
        w1: currency.format(a.hourlyRate),
        w2: currency.format(b.hourlyRate),
        w1Better: a.hourlyRate < b.hourlyRate,
        invertHigher: true,
      ),
      if (a.realExperienceYears != null || b.realExperienceYears != null)
        _CompareRow(
          label: 'سنوات الخبرة',
          w1: '${a.realExperienceYears ?? 0} سنوات',
          w2: '${b.realExperienceYears ?? 0} سنوات',
          w1Better: (a.realExperienceYears ?? 0) > (b.realExperienceYears ?? 0),
        ),
      _CompareRow(label: 'الموقع', w1: a.location, w2: b.location),
      _CompareRow(label: 'الفئة', w1: a.category, w2: b.category),
      _CompareRow(
        label: 'التوافر',
        w1: a.isAvailable ? 'متاحة' : 'غير متاحة',
        w2: b.isAvailable ? 'متاحة' : 'غير متاحة',
      ),
    ];
  }

  Widget _pickers() {
    Widget one(String label, WorkerModel? selected, int slot) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: context.mutedText,
              ),
            ),
            DropdownButton<WorkerModel>(
              isExpanded: true,
              value: selected,
              hint: const Text('اختر العاملة'),
              items: _pool
                  .map(
                    (w) => DropdownMenuItem(
                      value: w,
                      child: Text(
                        '${w.name} — ${w.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                if (slot == 0) {
                  _w1 = v;
                } else {
                  _w2 = v;
                }
              }),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        one('العاملة الأولى', _w1, 0),
        const SizedBox(width: 12),
        one('العاملة الثانية', _w2, 1),
      ],
    );
  }

  Widget _workerHeader(WorkerModel w, Set<String> favorites) {
    return Column(
      children: [
        AppAvatar(url: w.imageUrl, radius: 32, label: w.name),
        const SizedBox(height: 8),
        Text(
          w.name,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: context.ink,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          w.category,
          style: TextStyle(fontSize: 11, color: context.mutedText),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (w.verified)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 11,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 3),
                    Text(
                      'موثّقة',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _skillsList(List<String> skills) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: skills
          .map(
            (s) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                s,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String label;
  final String w1;
  final String w2;
  final bool? w1Better;
  final bool invertHigher;

  const _CompareRow({
    required this.label,
    required this.w1,
    required this.w2,
    this.w1Better,
    this.invertHigher = false,
  });

  @override
  Widget build(BuildContext context) {
    final w1Color = w1Better == true
        ? AppColors.success
        : w1Better == false
        ? AppColors.error
        : null;
    final w2Color = w1Better == true
        ? AppColors.error
        : w1Better == false
        ? AppColors.success
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              w1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: w1Color,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: context.stroke.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: context.mutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              w2,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: w2Color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
