import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import 'articles_screen.dart' show ArticlesDate, HelpArticle;

/// قراءة مقال واحد من مركز المساعدة.
///
/// حين يمرَّر المقال من القائمة يُعرض فوراً بلا إعادة جلب حتى لا تومض
/// الشاشة؛ وأما الوصول المباشر بالمعرّف (من الرابط) فيحمّله من
/// `GET /articles/:id` بحالات تحميل وخطأ وفراغ صريحة.
class ArticleReaderScreen extends StatefulWidget {
  final HelpArticle? article;
  final String id;

  const ArticleReaderScreen({super.key, this.article, this.id = ''});

  @override
  State<ArticleReaderScreen> createState() => _ArticleReaderScreenState();
}

class _ArticleReaderScreenState extends State<ArticleReaderScreen> {
  HelpArticle? _article;
  AsyncPhase _phase = AsyncPhase.loading;
  String _errorText = '';

  @override
  void initState() {
    super.initState();
    final passed = widget.article;
    if (passed != null) {
      _article = passed;
      _phase = AsyncPhase.ready;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.id.isEmpty) {
      setState(() => _phase = AsyncPhase.empty);
      return;
    }
    setState(() {
      _phase = AsyncPhase.loading;
      _errorText = '';
    });
    try {
      final res = await ApiClient.get('/articles/${widget.id}');
      if (!mounted) return;
      setState(() {
        _article = HelpArticle.from(res);
        _phase = AsyncPhase.ready;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = e.statusCode == 404 ? AsyncPhase.empty : AsyncPhase.error;
        _errorText = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          article == null ? 'المقال' : article.category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: AsyncStateView(
          phase: _phase,
          onRetry: _load,
          errorTitle: 'تعذّر تحميل المقال',
          errorSubtitle: _errorText.isEmpty
              ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
              : _errorText,
          emptyIcon: Icons.article_outlined,
          emptyTitle: 'هذه المقالة غير موجودة',
          emptySubtitle: 'ربما حُذفت من مركز المساعدة أو تغير رابطها',
          child: article == null
              ? const SizedBox.shrink()
              : _ArticleBody(article: article),
        ),
      ),
    );
  }
}

class _ArticleBody extends StatelessWidget {
  final HelpArticle article;
  const _ArticleBody({required this.article});

  /// المتن يفصل بين الفقرات بسطر فارغ كما يرسله الخادم.
  static List<String> _paragraphs(String content) => [
    for (final p in content.split(RegExp(r'\n\s*\n')))
      if (p.trim().isNotEmpty) p.trim(),
  ];

  @override
  Widget build(BuildContext context) {
    final paragraphs = _paragraphs(article.content);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        Reveal(
          index: 0,
          child: Text(
            article.title.isEmpty ? 'مقال بدون عنوان' : article.title,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              height: 1.5,
              letterSpacing: -0.2,
              color: context.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Reveal(
          index: 1,
          child: Wrap(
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
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    article.category,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              _ChipLine(
                icon: Icons.schedule_rounded,
                label: article.readTimeLabel,
              ),
              _ChipLine(
                icon: Icons.event_outlined,
                label: ArticlesDate.label(article.publishedAt),
              ),
              if (article.author.isNotEmpty)
                _ChipLine(icon: Icons.badge_outlined, label: article.author),
            ],
          ),
        ),
        if (article.summary.isNotEmpty) ...[
          const SizedBox(height: 16),
          Reveal(
            index: 2,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: BorderDirectional(
                  start: const BorderSide(color: AppColors.stroke),
                  end: const BorderSide(color: AppColors.primary, width: 3),
                ),
              ),
              child: Text(
                article.summary,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.85,
                  color: context.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        if (paragraphs.isEmpty)
          Text(
            'لا متن لهذه المقالة على الخادم بعد.',
            style: TextStyle(
              fontSize: 13,
              height: 1.8,
              color: context.mutedText,
            ),
          )
        else
          for (var i = 0; i < paragraphs.length; i++)
            Reveal(
              index: i + 3,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SelectableText(
                  paragraphs[i],
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 2.05,
                    letterSpacing: 0.05,
                    color: context.ink,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _ChipLine extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ChipLine({required this.icon, required this.label});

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
