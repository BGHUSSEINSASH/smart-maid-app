import 'package:flutter/material.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../widgets/motion.dart';
import 'legal_screen.dart' show supportEmail;

/// لوحات الشركات والإدارة تُدار من لوحة الويب، وليست في التطبيق.
/// تُعرض هذه الصفحة داخل الهيكل الذي فيه السحب، لا كلوحات تجريبية وهمية.
class UnsupportedRoleScreen extends StatelessWidget {
  final AppRole role;

  const UnsupportedRoleScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final isCompany = role == AppRole.company;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Column(
            children: [
              Reveal(
                index: 0,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: const Icon(
                    Icons.desktop_windows_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Reveal(
                index: 1,
                child: Text(
                  isCompany
                      ? 'حساب شركة — إدارته من لوحة الويب'
                      : 'حساب إدارة — إدارته من لوحة الويب',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: context.ink,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Reveal(
                index: 2,
                child: Text(
                  'لا يعرض التطبيق بيانات إدارية تجريبية. افتح موقع Servi '
                  'في المتصفح لإدارة حسابك وطلباتك.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.7,
                    color: context.mutedText,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Reveal(
                index: 3,
                child: SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'يمكنك من التطبيق',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: context.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _bullet(
                        context,
                        Icons.menu_rounded,
                        'فتح السحب أعلى الشاشة للوصول للإعدادات والعناوين',
                      ),
                      _bullet(
                        context,
                        Icons.logout_rounded,
                        'تسجيل الخروج من أسفل السحب',
                      ),
                      _bullet(
                        context,
                        Icons.mail_outline_rounded,
                        'طلب المساعدة: $supportEmail',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(BuildContext context, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.8, height: 1.5, color: context.ink),
            ),
          ),
        ],
      ),
    );
  }
}
