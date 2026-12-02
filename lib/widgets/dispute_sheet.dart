import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../data/repository.dart';
import 'app_sheet.dart';

/// نموذج فتح نزاع مرتبط بحجز فعلي على الخادم.
Future<void> openDisputeSheet(
  BuildContext context, {
  required String bookingId,
}) async {
  await showAppSheet<void>(
    context: context,
    title: 'فتح نزاع',
    subtitle: 'فريقنا سيراجع الحالة ويصلح النزاع خلال 48 ساعة',
    builder: (ctx) => _DisputeForm(bookingId: bookingId),
  );
}

class _DisputeForm extends StatefulWidget {
  final String bookingId;
  const _DisputeForm({required this.bookingId});

  @override
  State<_DisputeForm> createState() => _DisputeFormState();
}

class _DisputeFormState extends State<_DisputeForm> {
  static const categories = [
    'تأخير',
    'جودة الخدمة',
    'طلب استرداد',
    'سلوك غير لائق',
    'أخرى',
  ];

  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _detailCtrl = TextEditingController();
  String _category = categories.first;
  bool _submitting = false;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _detailCtrl.dispose();
    super.dispose();
  }

  /// كان الزر سابقاً يبتلع النقر بصمت عند النص القصير؛ الآن التحقق يمر عبر
  /// Form وتظهر رسالة تحت الحقل المعني، فيعرف المستخدم ما ينقصه.
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);

    String message;
    Color color;
    try {
      await TrustRepository.openDispute(
        bookingId: widget.bookingId,
        category: _category,
        subject: _subjectCtrl.text.trim(),
        detail: _detailCtrl.text.trim(),
      );
      message = 'تم استلام نزاعك، وسيُراجع خلال 48 ساعة';
      color = AppColors.primary;
    } on ApiException catch (e) {
      message = e.message;
      color = AppColors.error;
    }

    if (!mounted) return;
    setState(() => _submitting = false);
    // يُلتقط الماسنجر قبل إغلاق السحابة، لأن السياق يصبح غير حيّ بعدها.
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories
                .map(
                  (c) => ChoiceChip(
                    label: Text(c, style: const TextStyle(fontSize: 12)),
                    selected: _category == c,
                    selectedColor: AppColors.primary.withValues(alpha: 0.2),
                    onSelected: (_) => setState(() => _category = c),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _subjectCtrl,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: 'عنوان مختصر للمشكلة',
              filled: true,
              fillColor: context.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            validator: (v) {
              final t = v?.trim() ?? '';
              if (t.isEmpty) return 'اكتب عنواناً مختصراً';
              if (t.length < 3) return 'العنوان قصير جداً (3 أحرف على الأقل)';
              return null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _detailCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'اشرح التفاصيل',
              filled: true,
              fillColor: context.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            validator: (v) {
              final t = v?.trim() ?? '';
              if (t.isEmpty) return 'اشرح ما حدث';
              if (t.length < 10) {
                return 'التفاصيل قصيرة جداً (10 أحرف على الأقل)';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.gavel_rounded, size: 20),
              label: Text(
                _submitting ? 'جارٍ الإرسال…' : 'إرسال النزاع',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
