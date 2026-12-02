import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/nav/app_nav.dart';
import '../../../core/theme/adaptive.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/iraq.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/app_brand.dart';
import '../../../widgets/app_icons.dart';
import '../../../widgets/motion.dart';
import '../domain/app_role.dart';
import '../domain/password_strength.dart';
import 'auth_widgets.dart';

/// التسجيل على ثلاث مراحل: من هو الحساب، ثم بيانات الدخول، ثم الإحالة
/// والموافقة. كل مرحلة [Form] مستقل حتى لا يُتحقَّق حقلٌ غير ظاهر.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKeys = [
    GlobalKey<FormState>(),
    GlobalKey<FormState>(),
    GlobalKey<FormState>(),
  ];
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _referralCtrl = TextEditingController();

  AppRole _role = AppRole.customer;
  bool _hidePass = true;
  bool _hideConfirm = true;
  bool _accepted = false;
  int _step = 0;
  String? _notice;

  static const _stepLabels = [
    'نوع الحساب',
    'بيانات الدخول',
    'الإحالة والموافقة',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _referralCtrl.dispose();
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!(_formKeys[_step].currentState?.validate() ?? false)) return;
    Haptics.light();
    setState(() {
      _notice = null;
      _step += 1;
    });
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_step > 0) {
      setState(() {
        _notice = null;
        _step -= 1;
      });
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/login');
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKeys[_step].currentState?.validate() ?? false)) return;
    if (!_accepted) {
      setState(() => _notice = 'يجب الموافقة على الشروط والأحكام أولاً');
      return;
    }
    setState(() => _notice = null);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(authProvider.notifier)
        .register(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passCtrl.text,
          role: _role,
          phone: _phoneCtrl.text,
          referralCode: _referralCtrl.text,
        );
    if (!mounted) return;
    if (!ok) {
      setState(
        () => _notice = ref.read(authProvider).error ?? 'تعذر إنشاء الحساب',
      );
      return;
    }
    Haptics.success();
    final notice = ref.read(authProvider).notice;
    context.go('/');
    if (notice != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(notice),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.warning,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(authProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إنشاء حساب جديد'),
        automaticallyImplyLeading: false,
        leading: IconButton(
          // في RTL زر الرجوع يظهر يميناً والسهم يشير إليه.
          tooltip: _step == 0 ? 'رجوع' : 'المرحلة السابقة',
          onPressed: _back,
          icon: const Icon(Icons.arrow_forward_rounded, size: 22),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: context.headerGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Reveal(index: 0, child: Center(child: AppBrand(size: 58))),
                    const SizedBox(height: 14),
                    Reveal(index: 1, child: _StepRail(step: _step)),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        'المرحلة ${_step + 1} — ${_stepLabels[_step]}',
                        key: ValueKey(_step),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: context.mutedText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0.05, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Container(
                        key: ValueKey(_step),
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: context.surface,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: context.stroke),
                        ),
                        child: _stepBody(busy),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(bool busy) {
    switch (_step) {
      case 0:
        return Form(
          key: _formKeys[0],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _roleSelector(),
              if (_role != AppRole.customer) ...[
                const SizedBox(height: 12),
                _roleNote(),
              ],
              const SizedBox(height: 16),
              AuthField(
                controller: _nameCtrl,
                label: 'الاسم الكامل',
                icon: Icons.person_rounded,
                autofillHints: const [AutofillHints.name],
                textCapitalization: TextCapitalization.words,
                enabled: !busy,
                action: TextInputAction.next,
                validator: _validateName,
              ),
              const SizedBox(height: 14),
              AuthField(
                controller: _phoneCtrl,
                label: _role == AppRole.worker
                    ? 'رقم الجوال العراقي'
                    : 'رقم الجوال العراقي (اختياري)',
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                enabled: !busy,
                action: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                  LengthLimitingTextInputFormatter(14),
                ],
                validator: _validatePhone,
              ),
              const SizedBox(height: 18),
              _continueButton(busy),
            ],
          ),
        );
      case 1:
        final strength = PasswordStrength.evaluate(_passCtrl.text);
        return Form(
          key: _formKeys[1],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                controller: _emailCtrl,
                label: 'البريد الإلكتروني',
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                enabled: !busy,
                action: TextInputAction.next,
                validator: _validateEmail,
              ),
              const SizedBox(height: 14),
              AuthField(
                controller: _passCtrl,
                label: 'كلمة المرور',
                icon: Icons.lock_rounded,
                obscure: _hidePass,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !busy,
                action: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                validator: _validatePassword,
                suffix: ObscureToggle(
                  value: _hidePass,
                  onChanged: (v) => setState(() => _hidePass = v),
                ),
              ),
              if (_passCtrl.text.isNotEmpty) ...[
                const SizedBox(height: 10),
                _strengthBar(strength),
              ],
              const SizedBox(height: 14),
              AuthField(
                controller: _confirmCtrl,
                label: 'تأكيد كلمة المرور',
                icon: Icons.lock_outline_rounded,
                obscure: _hideConfirm,
                enabled: !busy,
                action: TextInputAction.done,
                validator: _validateConfirm,
                onSubmitted: (_) => _next(),
                suffix: ObscureToggle(
                  value: _hideConfirm,
                  onChanged: (v) => setState(() => _hideConfirm = v),
                ),
              ),
              const SizedBox(height: 18),
              _continueButton(busy),
            ],
          ),
        );
      default:
        return Form(
          key: _formKeys[2],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                controller: _referralCtrl,
                label: 'كود الإحالة (اختياري)',
                icon: Icons.card_giftcard_rounded,
                enabled: !busy,
                action: TextInputAction.next,
                inputFormatters: [
                  _UpperCaseFormatter(),
                  LengthLimitingTextInputFormatter(12),
                ],
                validator: _validateReferral,
              ),
              const SizedBox(height: 8),
              _consentTile(),
              const SizedBox(height: 6),
              AuthNotice(message: _notice),
              AuthSubmitButton(
                label: busy ? 'جارٍ الإنشاء…' : 'إنشاء الحساب',
                icon: Icons.person_add_alt_1_rounded,
                loading: busy,
                onPressed: _submit,
              ),
              TextButton(
                onPressed: busy ? null : () => context.go('/login'),
                child: Text(
                  'لديك حساب بالفعل؟ سجّل الدخول',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.mutedText,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _continueButton(bool busy) {
    return PressableScale(
      onTap: busy ? null : _next,
      child: SizedBox(
        height: 50,
        child: FilledButton.icon(
          onPressed: busy ? null : _next,
          icon: const Icon(Icons.arrow_back_rounded, size: 19),
          label: const Text('التالي'),
        ),
      ),
    );
  }

  Widget _roleSelector() {
    const items = [
      (AppRole.customer, Icons.home_work_rounded, 'عميل'),
      (AppRole.worker, AppIcons.cleaning, 'عاملة'),
      (AppRole.company, Icons.business_center_rounded, 'شركة'),
    ];
    return Row(
      children: [
        for (final (role, glyph, label) in items) ...[
          Expanded(
            child: Semantics(
              selected: _role == role,
              button: true,
              child: PressableScale(
                onTap: () {
                  Haptics.light();
                  setState(() => _role = role);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: _role == role
                        ? AppColors.primary.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _role == role ? AppColors.primary : context.stroke,
                      width: _role == role ? 1.6 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        glyph,
                        size: 22,
                        color: _role == role
                            ? AppColors.primary
                            : context.mutedText,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _role == role
                              ? AppColors.primary
                              : context.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (role != AppRole.company) const SizedBox(width: 10),
        ],
      ],
    );
  }

  /// لا لوحة شركات داخل التطبيق ولا توثيق تلقائي: النص يشرح الواقع قبل الإنشاء.
  Widget _roleNote() {
    final isWorker = _role == AppRole.worker;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isWorker
              ? Icons.verified_user_rounded
              : Icons.desktop_windows_rounded,
          size: 17,
          color: isWorker ? AppColors.success : AppColors.warning,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            isWorker
                ? 'لن يظهر ملفك للعملاء إلا بعد توثيق الهوية من صفحة التوثيق '
                      'داخل التطبيق.'
                : 'لوحة تحكم الشركات على موقع Servi لا داخل التطبيق. حساب '
                      'الشركة يستقبل الطلبات وتُدار جدوليته من المتصفح.',
            style: TextStyle(
              fontSize: 12.2,
              height: 1.5,
              color: context.mutedText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _consentTile() {
    void toggle() {
      Haptics.light();
      setState(() {
        _accepted = !_accepted;
        _notice = null;
      });
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: toggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // عقدة دلالية مستقلة: تنشيط الموافقة بقارئ الشاشة يبدّلها ولا يفتح
            // سياسة الخصوصية التي تجاورها في السطر نفسه.
            Semantics(
              checked: _accepted,
              button: true,
              label: 'الموافقة على الشروط وسياسة الخصوصية',
              onTap: toggle,
              child: Icon(
                _accepted
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: _accepted ? AppColors.primary : context.mutedText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: context.ink,
                  ),
                  children: [
                    const TextSpan(text: 'أوافق على '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: () => context.push('/legal/terms'),
                        child: const Text(
                          'الشروط والأحكام',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.primary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                    const TextSpan(text: ' و'),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: () => context.push('/legal/privacy'),
                        child: const Text(
                          'سياسة الخصوصية',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.primary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _strengthBar(PasswordStrength s) {
    const colors = [
      AppColors.error,
      AppColors.warning,
      AppColors.warning,
      AppColors.success,
      AppColors.success,
    ];
    final color = colors[s.score];
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= s.score
                          ? color
                          : context.stroke.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (i < 4) const SizedBox(width: 4),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 78,
          child: Text(
            s.label.isEmpty ? '' : 'قوّتها: ${s.label}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  static String? _validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'أدخل الاسم الكامل كما في هويتك';
    if (name.length < 2) return 'الاسم قصير جداً';
    return null;
  }

  String? _validatePhone(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      // العاملة يجب أن تكون قابلة للتواصل عند الحجز؛ للعميل حساب بلا رقم.
      return _role == AppRole.worker
          ? 'الجوال مطلوب ليتمكن العملاء من التواصل معك'
          : null;
    }
    if (!isValidIraqiMobile(raw)) return 'الصيغة: 07 يتبعها تسعة أرقام';
    return null;
  }

  static String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'أدخل البريد الإلكتروني';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'صيغة البريد غير صحيحة';
    }
    return null;
  }

  static String? _validatePassword(String? value) {
    if ((value ?? '').isEmpty) return 'اختر كلمة مرور';
    if (value!.length < 8) return 'كلمة المرور 8 أحرف على الأقل';
    return null;
  }

  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) return 'أعد كتابة كلمة المرور';
    if (value != _passCtrl.text) return 'كلمتا المرور غير متطابقتين';
    return null;
  }

  static String? _validateReferral(String? value) {
    final code = (value ?? '').trim();
    if (code.isEmpty) return null;
    // الخادم يرفض أقصر من أربعة أحرف.
    if (code.length < 4) return 'كود الإحالة أربعة أحرف على الأقل';
    return null;
  }
}

/// أشرطة تقدم المراحل الثلاث — عدد الخطوات يبقى أمام العين دائماً.
class _StepRail extends StatelessWidget {
  final int step;

  const _StepRail({required this.step});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              height: 5,
              decoration: BoxDecoration(
                color: i <= step
                    ? AppColors.primary
                    : context.stroke.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i < 2) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

/// أكواد الإحالة على الخادم أحرف كبيرة؛ التحويل يمنع خطأ المقارنة.
class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    return newValue.copyWith(
      text: upper,
      selection: TextSelection.collapsed(offset: upper.length),
      composing: TextRange.empty,
    );
  }
}
