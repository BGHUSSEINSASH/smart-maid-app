import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../data/models.dart';
import '../core/api/api_client.dart';
import '../providers/worker_provider.dart';
import '../widgets/motion.dart';

class CompletionScreen extends ConsumerStatefulWidget {
  final BookingModel booking;
  const CompletionScreen({super.key, required this.booking});

  @override
  ConsumerState<CompletionScreen> createState() => _CompletionScreenState();
}

class _CompletionScreenState extends ConsumerState<CompletionScreen> {
  final _otpCtrl = TextEditingController();
  late final List<bool> _checklist = List.filled(_items.length, false);

  /// الفحوصات تتبع نوع الخدمة الفعلية: قائمة تنظيف منزلي لا معنى لها على
  /// حجز رعاية أطفال، والعاملة توقّع على ما لم تفعله لا تقبله الشاشة.
  /// غير المعروف من التصنيف (لو أضافته الإدارة) يأخذ قائمة عامة صادقة.
  List<String> get _items {
    final service = widget.booking.service;
    if (service.contains('رعاية')) {
      return [
        'حُضّر المُتكفَّل عنه كما اتفقنا',
        'رُوعيت السلامة والنظافة',
        'أُبلغ الأهل بأي ملاحظة مهمة',
        'العميل راضٍ عن الخدمة',
      ];
    }
    if (service.contains('طبخ') || service.contains('مطبخ')) {
      return [
        'أُعدّت الوجبات المتفق عليها',
        'نُظّفت الأدوات ومكان الطبخ',
        'حُفظت المواد الغذائية بشكل سليم',
        'العميل راضٍ عن الخدمة',
      ];
    }
    return [
      'نُفّذت الخدمة المتفق عليها كاملة',
      'رُتّب المكان ونُظّف بعد العمل',
      'حُفظت أدوات العميل في مكانها',
      'العميل راضٍ عن الخدمة',
    ];
  }

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  bool get _allChecked => _checklist.every((c) => c);

  Future<void> _submit() async {
    // الكود يُقارَن على الخادم؛ هنا فقط فحص الشكل حتى لا تُرسل رسالة فارغة.
    if (_otpCtrl.text.trim().length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أدخل كود الإنهاء المكوّن من أربعة أرقام'),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!_allChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أكمل جميع فحوصات الإنهاء'),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // الإنهاء يُسجّل على الخادم، وهو من يحسب الأرباح والنقاط.
    try {
      await ApiClient.patch('/bookings/${widget.booking.id}/status', {
        'status': 'completed',
        // بلا الكود يرفض الخادم الإنهاء: العاملة لا تُحصّل خدمة لم يَقبلها
        // العميل بنفسه.
        'completionCode': _otpCtrl.text.trim(),
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // هذه شاشة العاملة: ما يُحدَّث هو قائمة أعمالتها على الخادم، لا حجوزاتها
    // هي. فشل التحديث يظهر في اللوحة عبر state.error، فلا رسالة نجاح كاذبة.
    await ref.read(workerProvider.notifier).load();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إنهاء المهمة بنجاح!'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إنهاء المهمة')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // OTP verification
            Reveal(
              index: 0,
              child: SurfaceCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.pin_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'تحقق بكود العميل',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'اطلب من العميل الكود الظاهر في تفاصيل حجزه:',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.mutedText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 10,
                        fontWeight: FontWeight.w900,
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: '••••',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Checklist
            Reveal(
              index: 1,
              child: SurfaceCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.checklist_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'قائمة الفحص',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_checklist.where((c) => c).length}/${_checklist.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...List.generate(_items.length, (i) {
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.success,
                        value: _checklist[i],
                        onChanged: (v) =>
                            setState(() => _checklist[i] = v ?? false),
                        title: Text(
                          _items[i],
                          style: TextStyle(fontSize: 13.5, color: context.ink),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Submit
            SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                ),
                onPressed: _submit,
                icon: const Icon(Icons.check_circle_rounded, size: 22),
                label: const Text(
                  'تأكيد إنهاء المهمة',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
