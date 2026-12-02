import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/session/session_store.dart';
import '../core/storage/local_store.dart';
import '../data/catalog.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/platform_provider.dart';
import '../providers/security_provider.dart';
import '../widgets/app_brand.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await LocalStore.hydrate();
    // أعلام المنصة: آخر نسخة معروفة تُرسم فوراً، والخادم يحدّثها في الخلفية
    // حتى لا تنتظر شاشة البدء شبكةً قد تستغرق ثوانٍ.
    ref.read(platformProvider.notifier).load();
    // كتالوج الخدمات: لقطة محفوظة تُعبّئ الذاكرة أولاً كي تبقى الشاشة عامرة
    // إن فشلت الشبكة، ثم يأتي تحديث الخادم فوقها.
    Catalog.hydrateFromCache();
    await Catalog.hydrate();
    await ref.read(authProvider.notifier).restoreSession();
    await ref.read(securityProvider.notifier).load();
    await Future.delayed(const Duration(milliseconds: 800));
    final onboarded = await SettingsPersistence.loadBool(
      SettingsPersistence.kOnboarded,
    );
    if (!mounted) return;
    // الزائر يصل للرئيسية ويتصفح، والتسجيل يُطلب عند الحجز.
    context.go(onboarded ? '/' : '/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: const AppBrand(size: 96),
              ),
              const SizedBox(height: 22),
              const Text(
                'Servi',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'خدماتك المنزلية بلمسة واحدة',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 36),
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
