import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../providers/currency_provider.dart';
import '../providers/favorites_provider.dart';
import 'app_icons.dart';
import 'app_image.dart';
import 'motion.dart';

/// The reference card for a worker in a list.
///
/// Kept in `widgets/` rather than inside `home_screen` so search, favourites,
/// compare and recommendations all inherit one visual + motion language.
///
/// Layout rule: every row holds at most one flexible text plus fixed-size
/// glyphs, so the card survives 320dp as well as tablets. Long Arabic labels
/// ellipsize instead of overflowing.
class WorkerCard extends ConsumerWidget {
  final WorkerModel worker;
  final VoidCallback onTap;
  final int staggerIndex;
  final bool reveal;
  final double avatarSize;

  /// نطاق وسم الـ Hero. القوائم لا تنفرد بشاشة: `IndexedStack` في الواجهة
  /// الرئيسية يبقي تبويب المنزل وتبويب الخدمات حيّين معاً في نفس المسار،
  /// فتكرّر الوسم نفسه لعاملة واحدة يستثني أثناء الانتقال. النطاق يجعل كل
  /// قائمة وسومها، والصفحة المقصودة تحمل نطاق من نقر عليها.
  final String heroScope;

  const WorkerCard({
    super.key,
    required this.worker,
    required this.onTap,
    this.staggerIndex = 0,
    this.reveal = true,
    this.avatarSize = 64,
    this.heroScope = 'home',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final isFav = ref.watch(favoritesProvider).contains(worker.id);
    final available = worker.isAvailable;

    Widget card = PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: AppRadius.card,
          border: Border.all(color: context.stroke),
          boxShadow: AppElevation.resting,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tight = constraints.maxWidth < 360;
            return Row(
              children: [
                _Avatar(
                  worker: worker,
                  size: tight ? 52 : avatarSize,
                  available: available,
                  heroScope: heroScope,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _NameRow(worker: worker, heroScope: heroScope),
                      const SizedBox(height: AppSpace.xs + 2),
                      _MetaRow(worker: worker),
                      if (tight) ...[
                        const SizedBox(height: AppSpace.xs + 2),
                        _PriceInline(
                          formatted: currency.format(worker.hourlyRate),
                          available: available,
                        ),
                      ],
                    ],
                  ),
                ),
                if (tight)
                  const SizedBox(width: AppSpace.xs)
                else ...[
                  const SizedBox(width: AppSpace.sm),
                  _PriceColumn(
                    formatted: currency.format(worker.hourlyRate),
                    available: available,
                  ),
                ],
                _FavouriteToggle(workerId: worker.id, liked: isFav),
              ],
            );
          },
        ),
      ),
    );

    if (reveal) {
      card = Reveal(index: staggerIndex, child: card);
    }

    return Semantics(
      container: true,
      button: true,
      label:
          '${worker.name}، ${worker.category}، تقييم ${worker.rating.toStringAsFixed(1)} من 5، ${worker.jobsCompleted} مهمة مكتملة، ${currency.format(worker.hourlyRate)} للساعة',
      child: card,
    );
  }
}

class _Avatar extends StatelessWidget {
  final WorkerModel worker;
  final double size;
  final bool available;
  final String heroScope;

  const _Avatar({
    required this.worker,
    required this.size,
    required this.available,
    required this.heroScope,
  });

  @override
  Widget build(BuildContext context) {
    final side = Hero(
      tag: 'worker-avatar-$heroScope-${worker.id}',
      child: SizedBox(
        width: size,
        height: size,
        child: ClipRRect(
          borderRadius: AppRadius.control,
          child: AppImage(url: worker.imageUrl, width: size, height: size),
        ),
      ),
    );

    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(start: 0, top: 2, child: side),
          PositionedDirectional(
            bottom: 0,
            start: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: context.surface,
                shape: BoxShape.circle,
                border: Border.all(color: context.stroke, width: 1),
              ),
              child: available
                  ? const PresenceDot(
                      color: AppColors.success,
                      size: 7,
                      animate: false,
                    )
                  : Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.textHint,
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameRow extends StatelessWidget {
  final WorkerModel worker;
  final String heroScope;

  const _NameRow({required this.worker, required this.heroScope});

  @override
  Widget build(BuildContext context) {
    final rated = worker.rating > 0;

    return Row(
      children: [
        Flexible(
          child: Hero(
            tag: 'worker-name-$heroScope-${worker.id}',
            child: Text(
              worker.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label.copyWith(fontSize: 15.5, color: context.ink),
            ),
          ),
        ),
        // شارة التوثيق + التقييم: تتقلّص معاً بدل أن تدفع الاسم للخارج.
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (worker.verified) ...[
                const SizedBox(width: AppSpace.xs),
                const Icon(
                  Icons.verified_rounded,
                  size: 14,
                  color: AppColors.primary,
                  semanticLabel: 'حساب موثّق',
                ),
              ],
              const SizedBox(width: AppSpace.sm),
              Icon(
                Icons.star_rounded,
                size: 14,
                color: rated ? AppColors.warning : context.mutedText,
              ),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  rated ? worker.rating.toStringAsFixed(1) : 'جديد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    color: context.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  final WorkerModel worker;

  const _MetaRow({required this.worker});

  @override
  Widget build(BuildContext context) {
    final location = worker.location.trim();
    final parts = <String>[
      worker.category,
      if (location.isNotEmpty) location,
      '${worker.jobsCompleted} مهمة'
          '${worker.reviewCount > 0 ? ' • ${worker.reviewCount} تقييم' : ''}',
    ];

    return Row(
      children: [
        Icon(
          AppIcons.category(worker.category),
          size: 13,
          color: context.mutedText,
        ),
        const SizedBox(width: AppSpace.xs + 2),
        Flexible(
          child: Text(
            parts.join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.caption.copyWith(color: context.mutedText),
          ),
        ),
      ],
    );
  }
}

class _PriceColumn extends StatelessWidget {
  final String formatted;
  final bool available;

  const _PriceColumn({required this.formatted, required this.available});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 92),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              formatted,
              maxLines: 1,
              style: AppType.label.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: (available ? AppColors.success : AppColors.warning)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            available ? 'متاحة' : 'مشغولة',
            style: AppType.micro.copyWith(
              color: available ? AppColors.success : AppColors.warning,
            ),
          ),
        ),
      ],
    );
  }
}

class _PriceInline extends StatelessWidget {
  final String formatted;
  final bool available;

  const _PriceInline({required this.formatted, required this.available});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            formatted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: (available ? AppColors.success : AppColors.warning)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            available ? 'متاحة' : 'مشغولة',
            style: AppType.micro.copyWith(
              color: available ? AppColors.success : AppColors.warning,
            ),
          ),
        ),
      ],
    );
  }
}

class _FavouriteToggle extends ConsumerWidget {
  final String workerId;
  final bool liked;

  const _FavouriteToggle({required this.workerId, required this.liked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      button: true,
      toggled: liked,
      checked: liked,
      label: liked ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
      child: SizedBox(
        width: AppSpace.touch,
        height: AppSpace.touch,
        child: IconButton(
          tooltip: liked ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          onPressed: () =>
              ref.read(favoritesProvider.notifier).toggle(workerId),
          icon: Icon(
            liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: liked ? AppColors.error : context.mutedText,
          ),
        ),
      ),
    );
  }
}
