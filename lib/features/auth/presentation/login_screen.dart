import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/nav/app_nav.dart';
import '../../../core/theme/adaptive.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/app_brand.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/motion.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _hidePass = true;
  String? _notice;
  String? _otpEmail;
  String? _otpError;
  bool _otpBusy = false;

  static const _supportEmail = 'servi.iq1@gmail.com';

  @override
  void initState() {
    super.initState();
    // تعليق الحساب يُكتشف أثناء استعادة الجلسة: السبب يجب أن يُقرأ هنا،
    // لا أن يُطرد المستخدم إلى شاشة دخول بلا تعليق.
    _notice = ref.read(authProvider).error;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _notice = null);
    final res = await ref
        .read(authProvider.notifier)
        .login(_emailCtrl.text, _passCtrl.text);
    if (!mounted) return;
    if (res) {
      Haptics.success();
      context.go('/');
      return;
    }
    final otp = ref.read(authProvider).otpRequiredEmail;
    if (otp != null) {
      // المرحلة 2: التوثيق ثنائي — يُطلب رمز المصادقة.
      Haptics.light();
      _otpEmail = otp;
    } else {
      setState(
        () => _notice = ref.read(authProvider).error ?? 'تعذر تسجيل الدخول',
      );
    }
  }

  Future<void> _submitOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length < 4) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أدخل الرمز الكامل')));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _otpBusy = true;
      _otpError = null;
    });
    final ok = await ref
        .read(authProvider.notifier)
        .loginWithOtp(_otpEmail!, code);
    if (!mounted) return;
    if (ok) {
      Haptics.success();
      context.go('/');
    } else {
      setState(() => _otpError = ref.read(authProvider).error);
    }
    if (mounted) setState(() => _otpBusy = false);
  }

  Future<void> _cancelOtp() async {
    setState(() {
      _otpEmail = null;
      _otpError = null;
    });
    await ref.read(authProvider.notifier).logout();
  }

  /// استعادة كلمة المرور عبر الدعم: لا خدمة بريد آلية في هذا الإصدار،
  /// فالطلب صادق ومباشر ويُسجَّل على جهاز المستخدم إن تعذّر فتح البريد.
  Future<void> _openRecovery() async {
    await showAppSheet<void>(
      context: context,
      title: 'استعادة كلمة المرور',
      subtitle:
          'لا يوجد تعيين تلقائي لكلمة المرور في هذا الإصدار. يتحقق الدعم '
          'من هويتك ثم يرسل رابط تعيين جديد إلى بريدك المسجّل.',
      builder: (sheetContext) => _RecoverySheet(
        email: _emailCtrl.text.trim(),
        supportEmail: _supportEmail,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final otpActive = _otpEmail != null;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: context.headerGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Container(
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: context.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: context.stroke),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        blurRadius: 28,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Reveal(
                          index: 0,
                          child: Center(
                            child: AppBrand(
                              size: 76,
                              animate: !MediaQuery.disableAnimationsOf(context),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Reveal(
                          index: 1,
                          child: Semantics(
                            header: true,
                            child: Text(
                              'مرحباً بعودتك',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: context.ink,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'سجّل دخولك لمتابعة حجوزاتك وخدماتك',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: context.mutedText,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Reveal(
                          index: 2,
                          child: otpActive ? const SizedBox.shrink() : AuthField(
                            controller: _emailCtrl,
                            label: 'البريد الإلكتروني',
                            icon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            action: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            enabled: !auth.isLoading,
                            validator: _validateEmail,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Reveal(
                          index: 3,
                          child: otpActive ? const SizedBox.shrink() : AuthField(
                            controller: _passCtrl,
                            label: 'كلمة المرور',
                            icon: Icons.lock_rounded,
                            obscure: _hidePass,
                            action: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            enabled: !auth.isLoading,
                            validator: _validatePassword,
                            onSubmitted: (_) => _submit(),
                            suffix: ObscureToggle(
                              value: _hidePass,
                              onChanged: (v) => setState(() => _hidePass = v),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Reveal(
                          index: 4,
                          child: otpActive
                              ? Column(children: [AuthNotice(message: _otpError), AuthSubmitButton(
                                  label: _otpBusy ? 'جارٍ التحقق…' : 'تأكيد الدخول',
                                  icon: Icons.verified_rounded,
                                  loading: _otpBusy,
                                  onPressed: _submitOtp,
                                ),
                                const SizedBox(height: 14),
                                TextButton(
                                  onPressed: _cancelOtp,
                                  child: const Text('رجوع'),
                                )])
                              : Column(
                                  children: [
                                    AuthNotice(message: _notice),
                                    AuthSubmitButton(
                                      label: auth.isLoading
                                          ? 'جارٍ الدخول…'
                                          : 'تسجيل الدخول',
                                      icon: Icons.login_rounded,
                                      loading: auth.isLoading,
                                      onPressed: _submit,
                                    ),
                                  ],
                                ),
                        ),
                        TextButton(
                          onPressed: _otpEmail != null
                              ? _cancelOtp
                              : (auth.isLoading ? null : _openRecovery),
                          child: Text(
                            _otpEmail != null ? 'رجوع' : 'نسيت كلمة المرور؟',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!otpActive)
                          const SizedBox(height: 6),
                        const SizedBox(height: 6),
                        Reveal(
                          index: 5,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'ليس لديك حساب؟',
                                style: TextStyle(
                                  color: context.mutedText,
                                  fontSize: 13,
                                ),
                              ),
                              TextButton(
                                onPressed: auth.isLoading
                                    ? null
                                    : () => context.push('/register'),
                                child: const Text('إنشاء حساب جديد'),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          // الزائر يصل للرئيسية ويتصفح، والتسجيل يُطلب عند الحجز.
                          onPressed: auth.isLoading
                              ? null
                              : () => context.go('/'),
                          child: Text(
                            'تصفح الخدمات كزائر',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: context.mutedText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'أدخل البريد الإلكتروني';
    // نفس صيغة zod في الخادم: بريد صالح بحرف @ ونقطة في النطاق.
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'صيغة البريد غير صحيحة';
    }
    return null;
  }

  static String? _validatePassword(String? value) {
    if ((value ?? '').isEmpty) return 'أدخل كلمة المرور';
    if (value!.length < 8) return 'كلمة المرور 8 أحرف على الأقل';
    return null;
  }
}

/// لوحة استعادة كلمة المرور: توضح صادقاً أنه لا تعيين آلي في هذا
/// الإصدار، وتنسخ بريد الدعم أو تفتح تطبيق البريد.
class _RecoverySheet extends StatelessWidget {
  final String email;
  final String supportEmail;

  const _RecoverySheet({required this.email, required this.supportEmail});

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: supportEmail));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ بريد الدعم'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _mail(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      queryParameters: {
        'subject': 'استعادة كلمة المرور — Servi',
        'body':
            'السلام عليكم،\nنسيت كلمة المرور لحسابي.\nالبريد المسجّل: $email',
      },
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذّر فتح تطبيق البريد — انسخ العنوان وأرسله يدوياً',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّر فتح تطبيق البريد — انسخ العنوان وأرسله يدوياً'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SurfaceCard(
          onTap: () => _copy(context),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بريد الدعم',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.mutedText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      supportEmail,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.copy_rounded, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => _mail(context),
          icon: const Icon(Icons.mail_outline_rounded, size: 19),
          label: const Text('فتح تطبيق البريد'),
        ),
        if (email.isEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'اكتب بريدك في الشاشة السابقة ليصل الطلب مع الحساب الصحيح.',
            style: TextStyle(fontSize: 12, color: context.mutedText),
          ),
        ],
      ],
    );
  }
}
