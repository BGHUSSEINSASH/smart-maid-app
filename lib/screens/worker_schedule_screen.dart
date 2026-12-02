import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../core/ui/time_format.dart';
import '../data/catalog.dart';
import '../data/iraq.dart';
import '../providers/holidays_provider.dart';
import '../widgets/motion.dart';

class WorkerScheduleScreen extends ConsumerStatefulWidget {
  const WorkerScheduleScreen({super.key});

  @override
  ConsumerState<WorkerScheduleScreen> createState() =>
      _WorkerScheduleScreenState();
}

class _WorkerScheduleScreenState extends ConsumerState<WorkerScheduleScreen> {
  /// أيام الإجازة كما هي محفوظة على الخادم (`YYYY-MM-DD`).
  Set<String> _leaveDates = {};
  bool _loading = true;
  String _loadError = '';

  /// السبعة أيام القادمة بدءاً من اليوم: العرض والتعديل يعملان على التواريخ
  /// نفسها، لا على ترتيب ثابت لأسماء الأيام.
  List<DateTime> get _week =>
      List.generate(7, (i) => DateTime.now().add(Duration(days: i)));

  bool _isOnLeave(DateTime date) => _leaveDates.contains(dateKey(date));

  bool _isWorkingDay(DateTime date) =>
      !isIraqiRestDay(date) && !_isOnLeave(date);

  /// سطر اليوم: إجازة العاملة المحفوظة أولاً، ثم عطلة أعلنها الخادم، ثم
  ///الراحة الأسبوعية الثابتة. العطلة لا تقلب اليوم إلى راحة من نفسها — هي
  ///إعلان رسمي لا حظر للعمل المنزلي، والعاملة تقرر يومها.
  String _subtitleFor(DateTime date, String? holiday) {
    if (_isOnLeave(date)) return 'إجازة محفوظة';
    if (holiday != null) return 'عطلة رسمية: $holiday';
    if (isIraqiRestDay(date)) return 'الجمعة: راحة أسبوعية';
    return Catalog.workingWindowLabel;
  }

  @override
  void initState() {
    super.initState();
    _loadLeave();
    // العطل معلنة من الخادم لا من التقويم المثبت في الهاتف: سنوات هجرية
    // مختلفة ومجلس وزراء يقرّر كل سنة.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(holidaysProvider.notifier).load(),
    );
  }

  Future<void> _loadLeave() async {
    try {
      final json = await ApiClient.get('/workers/me');
      final dates =
          (json['leaveDates'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[];
      if (!mounted) return;
      setState(() {
        _leaveDates = dates.toSet();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final week = _week;
    final now = DateTime.now();
    final holidaysByDate = ref.watch(holidayByDateProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('جدولي الأسبوعي')),
      body: Semantics(
        label: 'اسحب للتحديث',
        // إجازات العاملة تُعدَّل من لوحة الإدارة، فالسحب هنا هو الطريق الوحيد
        // لترى العاملة تغييرًا جرى وهي لا تزال داخل الشاشة.
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await _loadLeave();
            await ref.read(holidaysProvider.notifier).load();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // آخر عنصر يخرج كاملاً فوق شريط التنقل: المحتوى يمتد خلفه.
            padding: EdgeInsets.fromLTRB(
              AppSpace.gutter,
              AppSpace.gutter,
              AppSpace.gutter,
              MediaQuery.paddingOf(context).bottom + AppTabMetrics.workerHeight,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppColors.savingsGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _loading
                            ? 'جارٍ تحميل جدولك…'
                            : 'أسبوع ${iraqiDayMonth(now)} — '
                                  '${week.where(_isWorkingDay).length} أيام عمل',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_loadError.isNotEmpty) ...[
                Row(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 15,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'تعذّر تحميل إجازاتك المحفوظة: $_loadError',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _loadError = '');
                        _loadLeave();
                      },
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              ...week.indexed.map((e) {
                final date = e.$2;
                final hasShift = _isWorkingDay(date);
                final holiday = holidayNameFor(date, holidaysByDate);
                return Reveal(
                  index: e.$1,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hasShift ? AppColors.primary : AppColors.stroke,
                        width: hasShift ? 1.4 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: hasShift
                                ? AppColors.primary.withValues(alpha: 0.1)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${date.day}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kArabicWeekdays[date.weekday],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                _subtitleFor(date, holiday),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: hasShift
                                      ? AppColors.muted
                                      : AppColors.textHint,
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
                            color: hasShift
                                ? AppColors.success.withValues(alpha: 0.1)
                                : Colors.grey.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            hasShift ? 'وردية' : 'راحة',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: hasShift
                                  ? AppColors.success
                                  : AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final days = _week;
                    final pending = <String>{..._leaveDates};
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => StatefulBuilder(
                        builder: (ctx, setDialog) => AlertDialog(
                          title: const Text('طلب إجازة'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: days.map((date) {
                              final key = dateKey(date);
                              return CheckboxListTile(
                                dense: true,
                                title: Text(
                                  iraqiWeekdayDayMonth(date),
                                  style: const TextStyle(fontSize: 13),
                                ),
                                value: pending.contains(key),
                                activeColor: AppColors.primary,
                                subtitle: isIraqiRestDay(date)
                                    ? const Text(
                                        'راحة أسبوعية أصلاً',
                                        style: TextStyle(fontSize: 11),
                                      )
                                    : null,
                                onChanged: (v) => setDialog(() {
                                  v == true
                                      ? pending.add(key)
                                      : pending.remove(key);
                                }),
                              );
                            }).toList(),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                minimumSize: const Size(0, 42),
                              ),
                              onPressed: () async {
                                // يُحفظ على الخادم ثم تُعرض النتيجة منه — لا رسالة
                                // نجاح بلا حفظ فعلي (X5).
                                final windowKeys = days.map(dateKey).toSet();
                                final dates = <String>{
                                  ..._leaveDates.where(
                                    (d) => !windowKeys.contains(d),
                                  ),
                                  ...pending,
                                }.toList()..sort();
                                try {
                                  await ApiClient.patch('/workers/me/leave', {
                                    'dates': dates,
                                  });
                                } on ApiException catch (e) {
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'تعذّر حفظ الطلب: ${e.message}',
                                      ),
                                      backgroundColor: AppColors.error,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                setState(() => _leaveDates = dates.toSet());
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      dates.isEmpty
                                          ? 'تم إلغاء أيام الإجازة'
                                          : 'تم حفظ إجازة ${dates.length} أيام',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              child: const Text('إرسال الطلب'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.5),
                    ),
                  ),
                  icon: const Icon(Icons.beach_access_rounded, size: 18),
                  label: const Text('طلب إجازة'),
                ),
              ),
              const SizedBox(height: 14),
              const Center(
                child: Text(
                  'لتعديل وردياتك تواصلي مع إدارة الشركة',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textHint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
