import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../data/catalog.dart';
import '../providers/currency_provider.dart';
import '../providers/favorites_provider.dart';
import '../widgets/app_image.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  /// المفضلة محلية بالكامل (LocalStore) ولا تُقرأ من الشبكة، فمسار التحديث
  /// هنا هو إعادة بناء المجموعة من الكاش — لا فشل يُعرض لأنه لا نداء.
  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(favoritesProvider);
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favIds = ref.watch(favoritesProvider);
    final currency = ref.watch(currencyProvider);
    final all = [...Catalog.workers, ...Catalog.companyWorkers];
    final favorites = all.where((w) => favIds.contains(w.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('المفضلة'),
        // المقارنة تحتاج عاملتين محفوظتين، فالباب يُفتح فقط حين يوجد الاثنتان؛
        // مقارنتهما معاً من هنا هو الاستخدام الطبيعي لقائمة المحفوظات.
        actions: [
          if (favorites.length >= 2)
            TextButton.icon(
              onPressed: () => context.push(
                Uri(
                  path: '/compare',
                  queryParameters: {
                    'w1': favorites[0].id,
                    'w2': favorites[1].id,
                  },
                ).toString(),
              ),
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: const Text('مقارنة'),
            ),
        ],
      ),
      body: Semantics(
        label: 'اسحب للتحديث',
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => _refresh(ref),
          child: favorites.isEmpty
              ? AppEmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'لا توجد مفضلات بعد',
                  subtitle:
                      'اضغط على القلب لحفظ عاملاتك المفضلين والوصول إليهم بسرعة',
                  primaryLabel: 'تصفّح العاملات',
                  onPrimary: () => context.push('/search'),
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  itemCount: favorites.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final w = favorites[i];
                    return Reveal(
                      index: i,
                      child: PressableScale(
                        // البطاقة كاملة تفتح الملف الشخصي، وليس الصورة فقط.
                        // المسار الموحّد يبقي طيران Hero إلى الترويسة.
                        onTap: () => context.push('/worker/${w.id}'),
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              AppAvatar(
                                url: w.imageUrl,
                                radius: 27,
                                label: w.name,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      w.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '${w.category} • ${w.location}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'إزالة ${w.name} من المفضلة',
                                child: IconButton(
                                  tooltip: 'إزالة من المفضلة',
                                  icon: const Icon(
                                    Icons.favorite_rounded,
                                    color: AppColors.error,
                                  ),
                                  onPressed: () => ref
                                      .read(favoritesProvider.notifier)
                                      .toggle(w.id),
                                ),
                              ),
                              Text(
                                currency.format(w.hourlyRate),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
