import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/catalog.dart';
import '../data/iraq.dart';
import '../data/models.dart';
import '../providers/currency_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/illustrations.dart';
import '../widgets/worker_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  final String initialQuery;
  const SearchScreen({super.key, this.initialQuery = ''});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _queryCtrl = TextEditingController(
    text: widget.initialQuery,
  );
  String? _category;
  double _maxPrice = _maxPriceDefault;
  double _minRating = _minRatingDefault;
  String? _city;
  bool _availableOnly = false;

  /// حدود الفلاتر الافتراضية: تستخدمها الحقول وإعادة الضبط معاً حتى لا
  /// تختلف نقطة البداية عن الزر الذي يرجّع إليها.
  static const double _maxPriceDefault = 40;
  static const double _minRatingDefault = 0;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  void _resetFilters() {
    setState(() {
      _queryCtrl.clear();
      _category = null;
      _maxPrice = _maxPriceDefault;
      _minRating = _minRatingDefault;
      _city = null;
      _availableOnly = false;
    });
  }

  bool _matches(WorkerModel w) {
    final q = _queryCtrl.text.trim();
    if (q.isNotEmpty &&
        !(w.name.contains(q) ||
            w.category.contains(q) ||
            w.skills.any((s) => s.contains(q)))) {
      return false;
    }
    if (_category != null && w.category != _category) return false;
    if (w.hourlyRate > _maxPrice) return false;
    if (w.rating < _minRating) return false;
    if (_availableOnly && !w.isAvailable) return false;
    if (_city != null && _city != 'الكل') {
      // `بغداد - الكرادة` يجب أن يمر بفلتر `بغداد`.
      final needle = normalizeCity(_city!);
      final hay = normalizeCity(w.location);
      if (!hay.contains(needle) && cityIn(w.location) != _city) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final all = [...Catalog.workers, ...Catalog.companyWorkers];
    final results = all.where(_matches).toList();
    // قائمة المدن من المرجع العراقي، لا مما يشتقه الخادم: لو رجعت نسخة
    // واحدة من الفلوجة أو اختلاف في الكتابة ضاع كل شيء من الفلتر.
    final cities = ['الكل', ...kIraqiCities];

    return Scaffold(
      appBar: AppBar(title: const Text('بحث وفلترة')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: TextField(
              controller: _queryCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو الخدمة أو المهارة...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _queryCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _queryCtrl.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                for (final c in Catalog.categories)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        AppIcons.category(c),
                        size: 16,
                        color: _category == c
                            ? AppColors.primary
                            : context.mutedText,
                      ),
                      label: Text(
                        c,
                        style: TextStyle(
                          fontSize: 12,
                          color: _category == c
                              ? AppColors.primary
                              : context.mutedText,
                        ),
                      ),
                      selected: _category == c,
                      selectedColor: AppColors.primary.withValues(alpha: 0.15),
                      onSelected: (sel) =>
                          setState(() => _category = sel ? c : null),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.stroke),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.payments_rounded,
                      size: 17,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'أقصى سعر: ${currency.format(_maxPrice)}/ساعة',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _maxPrice,
                  min: 10,
                  max: _maxPriceDefault,
                  divisions: 6,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _maxPrice = v),
                ),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 17,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'أدنى تقييم: ${_minRating.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _minRating,
                  min: 0,
                  max: 5,
                  divisions: 5,
                  activeColor: AppColors.warning,
                  onChanged: (v) => setState(() => _minRating = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _city ?? 'الكل',
                        decoration: const InputDecoration(
                          labelText: 'المدينة',
                          contentPadding: EdgeInsets.symmetric(horizontal: 12),
                        ),
                        items: cities
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _city = v),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'متاحة فقط',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: _availableOnly,
                        activeThumbColor: AppColors.primary,
                        onChanged: (v) => setState(() => _availableOnly = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                // عدد النتائج من `results.length` الحقيقي. لا يُعرض حين
                // تكون النتائج صفراً، لأن الحالة الفارغة تتولّى شرح السبب.
                if (results.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.gutter,
                      0,
                      AppSpace.gutter,
                      AppSpace.sm,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        '${results.length} نتيجة',
                        style: AppType.caption.copyWith(
                          color: context.mutedText,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: results.isEmpty
                      ? _NoResults(onReset: _resetFilters)
                      : ListView.separated(
                          // آخر نتيجة يجب أن تخرج كاملة فوق شريط التنقل.
                          padding: EdgeInsets.fromLTRB(
                            AppSpace.gutter,
                            0,
                            AppSpace.gutter,
                            MediaQuery.paddingOf(context).bottom +
                                AppTabMetrics.customerHeight,
                          ),
                          itemCount: results.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpace.md),
                          itemBuilder: (context, i) => WorkerCard(
                            worker: results[i],
                            staggerIndex: i,
                            // نطاق 'search': التبويبان حيّان معاً في
                            // IndexedStack الواجهة، وبلا نطاق يتكرر الوسم
                            // نفسها للعاملة نفسها فيستثني الانتقال.
                            heroScope: 'search',
                            // المسار الموحّد /worker/:id: Hero يطير إلى
                            // ترويسة الملف مع انتقال fadeThrough بلا انزلاق.
                            onTap: () => context.push(
                              '/worker/${results[i].id}?scope=search',
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty results state.
///
/// The filter card above has a fixed height, so on a short viewport the
/// results slot can shrink below its content. Centering inside a scroll view
/// with a `minHeight` constraint keeps the message visible instead of
/// clipping it, which is what a plain `Center(child: Column)` did here.
///
/// The reset action has to stay inside that same scroll view: asking the user
/// to widen filters without a way to do it is a dead end, and a button placed
/// outside the scrolling slot would be the first thing clipped.
class _NoResults extends StatelessWidget {
  final VoidCallback onReset;

  const _NoResults({required this.onReset});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LineArt(kind: ArtKind.emptySearch, width: 116),
                const SizedBox(height: AppSpace.lg),
                Text(
                  'لا نتائج مطابقة',
                  style: AppType.title.copyWith(color: context.ink),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  'جرّب توسيع الفلاتر أو رفع السعر الأقصى',
                  style: AppType.body.copyWith(color: context.mutedText),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.lg),
                TextButton.icon(
                  onPressed: onReset,
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 19),
                  label: const Text('إعادة ضبط الفلاتر'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
