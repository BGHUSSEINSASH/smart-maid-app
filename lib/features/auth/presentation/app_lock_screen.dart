import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/adaptive.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/security_provider.dart';
import '../../../widgets/motion.dart';

/// شاشة قفل التطبيق — تدعم وضعين: التحقق (verify) والتعيين (setup).
class AppLockScreen extends ConsumerStatefulWidget {
  /// عند التعيين: بعد نجاح التعيين يُستدعى [onDone].
  final bool setupMode;
  final VoidCallback? onDone;

  /// يُستدعى عند نسيان الرمز: يخرج المستخدم ويعيد الدخول بكلمة المرور.
  final Future<void> Function()? onForgot;

  const AppLockScreen({
    super.key,
    this.setupMode = false,
    this.onDone,
    this.onForgot,
  });

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  String _firstPin = '';
  bool _confirming = false;
  String? _error;
  bool _busy = false;
  int _attempts = 0;
  late final AnimationController _shake;

  static const _len = 4;
  static const _maxAttempts = 5;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  /// اهتزاز أفقي قصير عند الخطأ — يوضّح الرفض دون قراءة رسالة فقط.
  void _shakeDots() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _shake.forward(from: 0);
  }

  Future<void> _onDigit(String d) async {
    if (_busy || _pin.length >= _len) return;
    setState(() {
      _error = null;
      _pin += d;
    });
    if (_pin.length == _len) {
      await Future.delayed(const Duration(milliseconds: 120));
      _submit();
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    if (widget.setupMode) {
      if (!_confirming) {
        setState(() {
          _firstPin = _pin;
          _pin = '';
          _confirming = true;
          _busy = false;
        });
        return;
      }
      if (_pin != _firstPin) {
        HapticFeedback.heavyImpact();
        _shakeDots();
        setState(() {
          _error = 'الرمزان غير متطابقين، حاول مجدداً';
          _pin = '';
          _firstPin = '';
          _confirming = false;
          _busy = false;
        });
        return;
      }
      await ref.read(securityProvider.notifier).setPin(_pin);
      if (mounted) widget.onDone?.call();
      return;
    }
    // وضع التحقق
    final ok = await ref.read(securityProvider.notifier).verifyPin(_pin);
    if (!mounted) return;
    if (ok) {
      widget.onDone?.call();
    } else {
      HapticFeedback.heavyImpact();
      _attempts += 1;
      _shakeDots();
      setState(() {
        _pin = '';
        _busy = false;
        _error = _attempts >= _maxAttempts
            ? 'محاولات كثيرة. سجّل الخروج واستخدم كلمة المرور.'
            : 'الرمز غير صحيح ($_attempts/$_maxAttempts)';
      });
    }
  }

  Future<void> _forgot() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نسيت رمز الحماية؟'),
        content: const Text(
          'لا يمكن استعادة الرمز. سيتم تسجيل الخروج، ويمكنك الدخول بكلمة '
          'المرور ثم تعيين رمز جديد من الإعدادات.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.onForgot?.call();
  }

  String get _title {
    if (widget.setupMode) {
      return _confirming ? 'أعد إدخال الرمز للتأكيد' : 'أنشئ رمز الحماية';
    }
    return 'أدخل رمز الحماية';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: context.headerGradient),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              Reveal(
                index: 0,
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 1,
                child: Text(
                  _title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: context.ink,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              AnimatedBuilder(
                animation: _shake,
                builder: (context, child) => Transform.translate(
                  offset: Offset(
                    math.sin(_shake.value * math.pi * 4) *
                        7 *
                        (1 - _shake.value),
                    0,
                  ),
                  child: child,
                ),
                child: _dots(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 20,
                child: _error != null
                    ? Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
              const Spacer(),
              _keypad(),
              if (!widget.setupMode && widget.onForgot != null)
                TextButton(
                  // يبقى مفعّلاً حتى بعد تجاوز الحد — وإلا حُبس المستخدم (X6).
                  onPressed: _forgot,
                  child: Text(
                    _attempts >= _maxAttempts
                        ? 'سجّل الخروج لاستعادة الوصول'
                        : 'نسيت رمز الحماية؟',
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_len, (i) {
        final filled = i < _pin.length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 9),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.primary : Colors.transparent,
            border: Border.all(
              color: filled
                  ? AppColors.primary
                  : (_error != null ? AppColors.error : context.mutedText),
              width: 2,
            ),
          ),
        );
      }),
    );
  }

  Widget _keypad() {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '<'];
    return Reveal(
      index: 2,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: keys.map((k) {
            if (k.isEmpty) return const SizedBox.shrink();
            final isBack = k == '<';
            return Material(
              color: AppColors.primary.withValues(alpha: 0.06),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  isBack ? _backspace() : _onDigit(k);
                },
                child: Center(
                  child: isBack
                      ? Semantics(
                          button: true,
                          label: 'حذف الرقم الأخير',
                          child: const Icon(
                            Icons.backspace_rounded,
                            color: AppColors.primary,
                          ),
                        )
                      : Text(
                          k,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
