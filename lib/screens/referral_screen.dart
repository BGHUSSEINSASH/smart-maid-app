import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../providers/loyalty_provider.dart';
import '../widgets/motion.dart';

class ReferralScreen extends ConsumerStatefulWidget {
  const ReferralScreen({super.key});

  @override
  ConsumerState<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends ConsumerState<ReferralScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() => ref.read(referralProvider.notifier).load();

  @override
  Widget build(BuildContext context) {
    final referral = ref.watch(referralProvider);
    final code = referral.code;

    return Scaffold(
      appBar: AppBar(title: const Text('ادعُ أصدقاءك')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (referral.error != null) ...[
              _ErrorBar(message: referral.error!, onRetry: _load),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 8),
            const Center(
              child: Icon(
                Icons.card_giftcard_rounded,
                size: 56,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'ادعُ صديقاً، تربحان معاً!',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'يمنح الكود صديقك 100 نقطة، ويمنحك 100 نقطة\nمقابل كل صديق يستخدم كودك.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.7,
                  color: AppColors.muted,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  Text(
                    'كود الإحالة الخاص بك',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white38, width: 1.2),
                    ),
                    child: referral.isLoading && code.isEmpty
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            code.isNotEmpty ? code : '—',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: code.isEmpty
                              ? null
                              : () {
                                  Clipboard.setData(ClipboardData(text: code));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('تم نسخ $code'),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: const Text('نسخ الكود'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: code.isEmpty
                              ? null
                              : () async {
                                  // فتح ورقة المشاركة الحقيقية بدل النسخ فقط.
                                  await SharePlus.instance.share(
                                    ShareParams(
                                      text:
                                          'استخدم كود $code في تطبيق Servi واحصل على 100 نقطة عند تسجيلك!',
                                    ),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.share_rounded, size: 17),
                          label: const Text('مشاركة'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                _StatCard(
                  value: '${referral.invitedCount}',
                  label: 'صديق استخدم كودك',
                ),
                const SizedBox(width: 12),
                _StatCard(
                  value: '${referral.pointsEarned}',
                  label: 'نقطة من الإحالة',
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'كيف تعمل الإحالة؟',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ...const [
              ('1', 'شارك كودك مع أصدقائك عبر أي وسيلة'),
              ('2', 'يسجّل صديقك ويُدخل الكود قبل أول حجز'),
              ('3', 'يحصل صديقك على 100 نقطة فور استخدام الكود'),
              ('4', 'تحصل أنت على 100 نقطة عن كل صديق'),
            ].indexed.map(
              (e) => Reveal(
                index: e.$1,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        child: Text(
                          e.$2.$1,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          e.$2.$2,
                          style: const TextStyle(fontSize: 13, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'الكود يُستخدم مرة واحدة لكل حساب وقبل أول حجز فقط. النقاط تُضاف إلى '
              'رصيدك وتُصرف على الحجوزات.',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorBar({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, height: 1.5),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  const _StatCard({required this.value, required this.label});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.stroke),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
