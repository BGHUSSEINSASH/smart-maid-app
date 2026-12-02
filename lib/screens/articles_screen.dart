import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import 'article_reader_screen.dart';

/// مقال من مركز المساعدة، بنفس الحقول التي يرسلها `GET /articles`.
///
/// الخادم يسمّي المتن `content` ويضيف `summary`؛ الحفظ هنا مطابق للمصدر
/// حتى لا تُختَرع حقول غير موجودة.
class HelpArticle {
  final String id;
  final String title;
  final String summary;
  final String category;
  final String content;
  final String author;
  final String publishedAt;
  final int readTime;

  const HelpArticle({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.content,
    required this.author,
    required this.publishedAt,
    required this.readTime,
  });

  factory HelpArticle.from(Map<String, dynamic> j) => HelpArticle(
    id: j['id']?.toString() ?? '',
    title: j['title']?.toString() ?? '',
    summary: j['summary']?.toString() ?? '',
    category: j['category']?.toString() ?? '',
    content: (j['content'] ?? j['body'])?.toString() ?? '',
    author: j['author']?.toString() ?? '',
    publishedAt: j['publishedAt']?.toString() ?? '',
    readTime: (j['readTime'] as num?)?.toInt() ?? 0,
  );

  String get readTimeLabel => switch (readTime) {
    <= 0 => 'مدة قراءة غير محددة',
    1 => 'دقيقة واحدة',
    2 => 'دقيقتان',
    <= 10 => '$readTime دقائق',
    _ => '$readTime دقيقة',
  };
}

/// تواريخ الخادم `YYYY-MM-DD` تُقرأ بأشهرها العراقية، والمصدر نفسه يظهر عند
/// فشل التحليل بدل اختراع تاريخ.
class ArticlesDate {
  ArticlesDate._();

  static String label(String raw) {
    if (raw.isEmpty) return 'بدون تاريخ';
    return iraqiMonthPeriod(raw);
  }
}

/// مركز المساعدة: مقالات الخادم مجمّعة بفئاتها العربية مع بحث محلي.
///
/// البحث والتصفية على ما هو محمّل فعلاً لا على نداء جديد لكل حرف؛ والقائمة
/// الفارغة تُعرض بفراغ حقيقي بدل أمثلة تجريبية.
class ArticlesScreen extends StatefulWidget {
  const ArticlesScreen({super.key});

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends State<ArticlesScreen> {
  final TextEditingController _search = TextEditingController();

  List<HelpArticle> _all = const [];
  AsyncPhase _phase = AsyncPhase.loading;
  String _errorText = '';
  String _category = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _phase = AsyncPhase.loading;
      _errorText = '';
    });
    try {
      final res = await ApiClient.get('/articles');
      final list = res['articles'];
      setState(() {
        _all = [
          if (list is List)
            for (final e in list)
              if (e is Map<String, dynamic>) HelpArticle.from(e),
        ];
        _phase = _all.isEmpty ? AsyncPhase.empty : AsyncPhase.ready;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = AsyncPhase.error;
        _errorText = e.message;
      });
    }
  }

  /// فئات موجودة فعلاً في بيانات الخادم، بترتيب الظهور الأول.
  List<String> get _categories {
    final seen = <String>[];
    for (final a in _all) {
      if (a.category.isNotEmpty && !seen.contains(a.category)) {
        seen.add(a.category);
      }
    }
    return seen;
  }

  List<HelpArticle> get _filtered {
    final q = _search.text.trim();
    return [
      for (final a in _all)
        if ((_category.isEmpty || a.category == _category) &&
            (q.isEmpty ||
                a.title.contains(q) ||
                a.summary.contains(q) ||
                a.content.contains(q)))
          a,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مركز المساعدة')),
      body: SafeArea(
        child: Column(
          children: [
            _SearchField(
              controller: _search,
              count: _all.length,
              onChanged: (_) => setState(() {}),
            ),
            if (_phase == AsyncPhase.ready && _categories.isNotEmpty)
              _CategoryRow(
                categories: _categories,
                selected: _category,
                onSelected: (c) {
                  Haptics.light();
                  setState(() => _category = c);
                },
              ),
            Expanded(
              child: AsyncStateView(
                phase: _phase,
                onRetry: _load,
                // السحب على قائمة المقالات وحدها: حقل البحث وصفّ الفئات يبقى
                // في مكانه، والمستخدم يحدّث المحتوى لا أدواته.
                onRefresh: _load,
                errorTitle: 'تعذّر تحميل المقالات',
                errorSubtitle: _errorText.isEmpty
                    ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
                    : _errorText,
                emptyIcon: Icons.help_center_outlined,
                emptyTitle: 'لا مقالات منشورة بعد',
                emptySubtitle:
                    'تُنشر المقالات على الخادم ويظهر هنا عنوانها ومتنها وزمن قراءتها',
                child: _buildList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    final items = _filtered;
    if (items.isEmpty) return _NoMatches(onClear: _clearFilters);

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final article = items[i];
        return Reveal(
          index: i,
          child: PressableScale(
            onTap: () => _open(article),
            child: _ArticleCard(article: article),
          ),
        );
      },
    );
  }

  /// المقال المحمّل يُمرَّر كما هو: لا إعادة جلب عند الفتح حتى لا تومض الشاشة.
  void _open(HelpArticle article) {
    Haptics.light();
    AppNav.push(context, ArticleReaderScreen(article: article));
  }

  void _clearFilters() {
    _search.clear();
    setState(() => _category = '');
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final int count;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'مقالات إرشادية للبيت العراقي',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            count == 0
                ? 'لم تُحمّل أي مقالة بعد'
                : 'متوفر على الخادم: $count مقالة',
            style: TextStyle(fontSize: 11.5, color: context.mutedText),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: 'ابحث في العنوان أو المتن',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  const _CategoryRow({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    // بارتفاع حرّ بدل `SizedBox(height: 44)`: الرقائق تأخذ طول نصها، فمقياس
    // الخط الكبير يمدّ الصفّ بدل أن يقصّ أطراف الرقائق.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          for (final c in ['الكل', ...categories])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(c),
                selected: selected == c || (c == 'الكل' && selected.isEmpty),
                onSelected: (_) => onSelected(c == 'الكل' ? '' : c),
                selectedColor: AppColors.primarySoft,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: (selected == c || (c == 'الكل' && selected.isEmpty))
                      ? AppColors.primaryDark
                      : context.mutedText,
                ),
                side: BorderSide(color: context.stroke),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  final HelpArticle article;
  const _ArticleCard({required this.article});

  @override
  Widget build(BuildContext context) {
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
                  article.title.isEmpty ? 'مقال بدون عنوان' : article.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    height: 1.45,
                    color: context.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.article_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (article.summary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              article.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.65,
                color: context.mutedText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (article.category.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    article.category,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.aquaStrong,
                    ),
                  ),
                ),
              _Meta(icon: Icons.schedule_rounded, label: article.readTimeLabel),
              _Meta(
                icon: Icons.event_outlined,
                label: ArticlesDate.label(article.publishedAt),
              ),
              if (article.author.isNotEmpty)
                _Meta(icon: Icons.badge_outlined, label: article.author),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'افتح المقال',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_back_rounded,
                size: 15,
                color: AppColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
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

/// فراغ بعد التصفية ≠ فراغ من الخادم؛ تُعرض رسالة بحث صريحة مع زر تصفير.
class _NoMatches extends StatelessWidget {
  final VoidCallback onClear;
  const _NoMatches({required this.onClear});

  @override
  Widget build(BuildContext context) {
    // نفس لغة الحالات الفارغة في التطبيق كله. الفعل يُعرض كبديل لا كزر عريض:
    // «تصفير المرشحات» يغيّر ما على الشاشة، لا ما على الخادم، فلا يستحق وزن
    // زر أساسي يوحي بإعادة جلب.
    return AppEmptyState(
      icon: Icons.search_off_rounded,
      title: 'لا مقالة تطابق بحثك',
      subtitle: 'جرّب كلمة أخرى أو أعد الفئات كلها',
      secondaryLabel: 'تصفير البحث والفئة',
      onSecondary: onClear,
    );
  }
}
