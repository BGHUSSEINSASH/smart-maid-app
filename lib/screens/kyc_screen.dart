import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../providers/auth_provider.dart';

/// التحقق من هوية العاملة برقم بطاقة الوطنية العراقية.
///
/// الخادم يحفظ الرقم مقنّعاً (`1234****7890`) ولا يستقبل صوراً؛ لا تُعرض
/// هنا أي واجهة رفع صورة لأن ذلك المسار غير موجود فعلاً.
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _nameCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  String _status = 'loading';
  bool _sending = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = ref.read(authProvider).user?.name ?? '';
    _loadStatus();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nationalIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final res = await ApiClient.get('/kyc/status');
      if (!mounted) return;
      setState(() => _status = res['status']?.toString() ?? 'none');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _status = 'error');
      _error = e.message;
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final id = _nationalIdCtrl.text.trim();
    if (name.length < 2) {
      _showError('اكتبي الاسم الثلاثي كما في بطاقة الوطنية');
      return;
    }
    if (!RegExp(r'^\d{11}$').hasMatch(id)) {
      _showError('رقم البطاقة الوطنية أحد عشر رقماً بدون حروف أو مسافات');
      return;
    }
    setState(() => _sending = true);
    try {
      await ApiClient.post('/kyc/verify', {'fullName': name, 'nationalId': id});
      if (!mounted) return;
      setState(() => _status = 'pending');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إرسال الطلب للمراجعة'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locked = _status == 'pending' || _status == 'approved';

    return Scaffold(
      appBar: AppBar(title: const Text('التحقق من الهوية')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusCard(status: _status, error: _error),
            if (locked) const SizedBox(height: 24),
            if (locked)
              Text(
                _status == 'approved'
                    ? 'هويتك موثّقة. لا حاجة لإعادة إرسال الطلب.'
                    : 'طلبك قيد المراجعة، وتُبلغين بالنتيجة هنا وفي الإشعارات.',
                style: TextStyle(fontSize: 13, color: context.mutedText),
              ),
            if (!locked) ...[
              const SizedBox(height: 22),
              const Text(
                'الاسم كما في البطاقة',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'مثال: فاطمة كاظم الجبوري',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'رقم البطاقة الوطنية',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                'أحد عشر رقماً، ويُحفظ مقنّعاً ولا يُشارك مع العميل.',
                style: TextStyle(fontSize: 12, color: context.mutedText),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nationalIdCtrl,
                keyboardType: TextInputType.number,
                maxLength: 11,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  hintText: 'مثال: 12345678901',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 54,
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _submit,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.verified_user_outlined, size: 18),
                  label: Text(
                    _sending ? 'جارٍ الإرسال...' : 'إرسال طلب التحقق',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String status;
  final String error;

  const _StatusCard({required this.status, required this.error});

  @override
  Widget build(BuildContext context) {
    final (icon, color, title, body) = switch (status) {
      'loading' => (
        Icons.hourglass_top_rounded,
        AppColors.muted,
        'جارٍ التحقق من حالتك…',
        '',
      ),
      'error' => (
        Icons.cloud_off_rounded,
        AppColors.warning,
        'تعذّر تحميل حالة التحقق',
        error,
      ),
      'approved' => (
        Icons.verified_rounded,
        AppColors.success,
        'الهوية موثّقة',
        'يمكن للعملاء رؤية أن ملفك موثّق.',
      ),
      'pending' => (
        Icons.hourglass_empty_rounded,
        AppColors.primary,
        'الطلب قيد المراجعة',
        'تراجع الإدارة الطلب عادة خلال 24 ساعة.',
      ),
      'rejected' => (
        Icons.cancel_rounded,
        AppColors.error,
        'رُفض الطلب السابق',
        'أعيدي إرسال البيانات بعد تصحيحها.',
      ),
      _ => (
        Icons.badge_outlined,
        AppColors.primary,
        'لم تُرسلي بيانات التحقق بعد',
        'التحقق يرفع ثقة العملاء بملفك.',
      ),
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppRadii.card,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: color,
                  ),
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: TextStyle(fontSize: 12.5, color: context.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
