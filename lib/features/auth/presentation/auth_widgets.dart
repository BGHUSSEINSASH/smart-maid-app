import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/adaptive.dart';
import '../../../widgets/motion.dart';

/// حقل إدخال موحّد لشاشات المصادقة — يعمل داخل [Form] ويتحقق أثناء الكتابة.
class AuthField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final String? errorText;
  final FormFieldValidator<String>? validator;
  final List<String>? autofillHints;
  final bool enabled;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? action;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
    this.errorText,
    this.validator,
    this.autofillHints,
    this.enabled = true,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.action,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      textInputAction: action,
      autofillHints: autofillHints,
      enabled: enabled,
      maxLines: obscure ? 1 : maxLines,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      validator: validator,
      // الخطأ يظهر بعد أول تفاعل فقط، لا قبل أن يكتب المستخدم شيئاً.
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: suffix,
        errorText: errorText,
      ),
    );
  }
}

/// مفتاح إظهار/إخفاء كلمة المرور — مستقل لكل حقل حتى تُقارَن الكلمتان فعلاً.
class ObscureToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const ObscureToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // الوصف يتبع الحالة الفعلية حتى لا يقرأ قارئ الشاشة «إظهار» والكلمة ظاهرة.
    final label = value ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور';
    return IconButton(
      icon: Icon(
        value ? Icons.visibility_off_rounded : Icons.visibility_rounded,
      ),
      tooltip: label,
      onPressed: () => onChanged(!value),
    );
  }
}

/// زر الإرسال الموحّد: دوّار أثناء العمل + انضغاط لمسي.
class AuthSubmitButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback? onPressed;

  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.icon,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: loading ? null : onPressed,
      child: SizedBox(
        height: 54,
        child: ElevatedButton.icon(
          onPressed: loading ? null : onPressed,
          icon: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(icon, size: 19),
          label: Text(label),
        ),
      ),
    );
  }
}

/// رسالة خطأ واحدة فوق الزر، تتبدّل بحركة بدل رسائل عابرة تختفي قبل القراءة.
class AuthNotice extends StatelessWidget {
  final String? message;
  final bool isError;

  const AuthNotice({super.key, this.message, this.isError = true});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: message == null || message!.isEmpty
          ? const SizedBox(height: 0)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: (isError ? AppColors.error : AppColors.warning)
                    .withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isError ? AppColors.error : AppColors.warning,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isError
                        ? Icons.error_outline_rounded
                        : Icons.info_outline_rounded,
                    size: 18,
                    color: isError ? AppColors.error : AppColors.warning,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      message!,
                      style: TextStyle(
                        fontSize: 12.8,
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
