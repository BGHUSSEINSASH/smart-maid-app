import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../data/catalog.dart';
import '../providers/currency_provider.dart';
import '../widgets/app_icons.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  /// hydrate() هو مسار التحميل الحقيقي للكتالوج (يغذّي Catalog.workors من
  /// `GET /workers/search`)؛ يخلط ApiException.message في loadError بدل
  /// رميها، فالسحب يعيد المحاولة ويعرض السبب إن فشل — بلا ابتلاع.
  Future<void> _refresh() async {
    await Catalog.hydrate();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    // الأسعار الحقيقية وحدها: كل خدمة إضافية بسعرها المخزّن، معروضة بعملة
    // المستخدم. أي قائمة أسعار ثابتة أخرى في هذه الشاشة كانت أرقاماً مختلقة.
    final sections = <_CatalogSection>[
      _CatalogSection(
        title: 'الأسعار',
        subtitle: 'الخدمات الإضافية بسعرها المعلن',
        items: [
          'سعر الساعة على صفحة كل عاملة، ويُعرض بالدولار أو الدينار',
          for (final e in Catalog.extraServices)
            '${e.name} — ${currency.format(e.priceUsd)}',
        ],
      ),
      ..._sections,
    ];

    final loadError = Catalog.loadError;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('الخدمات المتاحة')),
      body: Semantics(
        label: 'اسحب للتحديث',
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            // آخر خطأ تحميل إن وُجد — لا يُعرض على اللانهاية لكن السحب
            // يعيد المحاولة ويحدّث هذه الرسالة.
            itemCount: sections.length + 1 + (loadError == null ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              if (index == 0) return const _HeroCard();
              if (loadError != null && index == sections.length + 1) {
                return _HydrateFailure(message: loadError, onRetry: _refresh);
              }
              final section = sections[index - 1];

              return Card(
                color: AppColors.panel,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.card,
                  side: const BorderSide(color: AppColors.border),
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  iconColor: AppColors.primary,
                  collapsedIconColor: AppColors.muted,
                  title: Text(
                    section.title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    section.subtitle,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  children: [
                    const SizedBox(height: 6),
                    ...section.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 7, right: 10),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                item,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// آخر خطأ تحميل من الخادم — مع زر إعادة، لأن السحب وحده غير مكتشَف.
class _HydrateFailure extends StatelessWidget {
  const _HydrateFailure({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            color: AppColors.warning,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              AppIcons.cleaning,
              color: AppColors.primary,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الخدمات المتاحة',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${Catalog.categories.length} أصناف أساسية و'
                  '${Catalog.extraServices.length} خدمات إضافية بأسعارها المعلنة',
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.aquaSoft,
              borderRadius: AppRadii.pill,
            ),
            child: Text(
              '${Catalog.categories.length + Catalog.extraServices.length} خدمة',
              style: const TextStyle(
                color: AppColors.aquaStrong,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogSection {
  final String title;
  final String subtitle;
  final List<String> items;

  const _CatalogSection({
    required this.title,
    required this.subtitle,
    required this.items,
  });
}

const List<_CatalogSection> _sections = [
  _CatalogSection(
    title: 'الخدمات',
    subtitle: 'الخدمات الأساسية والمتقدمة',
    items: [
      'تنظيف منزلي',
      'رعاية أطفال',
      'طبخ منزلي',
      'رعاية مسنين',
      'تنظيف عميق',
      'تنظيف المكاتب',
      'هذه أصناف البحث نفسها؛ العاملة تختار ما تقدّمه منها عند إنشاء ملفها',
    ],
  ),
  _CatalogSection(
    title: 'التوفرية',
    subtitle: 'أوقات مرنة وخدمة يومية',
    items: [
      'حجوزات من الثامنة صباحاً حتى الخامسة مساءً',
      'السبت إلى الخميس: أيام العمل',
      'الجمعة راحة أسبوعية للعاملات',
      'حجز في نفس اليوم متاح',
      'توفر عند الطلب الطارئ',
      'جدول زمني مرن حسب احتياجك',
      'وقت تقديري للخدمة: 2-4 ساعات',
      'إمكانية تمديد الخدمة بطلب إضافي',
      'حجز للشهر القادم مفتوح',
      'نقاطك تُستبدل بخصم على الحجوزات',
    ],
  ),
  _CatalogSection(
    title: 'التقييمات',
    subtitle: 'مؤشرات الرضا والجودة',
    items: [
      'يظهر متوسط التقييم لكل عاملة على صفحتها',
      'التقييمات من عملاء حقيقيين بعد إتمام الخدمة',
      'تقييم 1 إلى 5 نجوم مع تعليق نصي',
      'يمكنك الإبلاغ عن أي تقييم مخالف من داخل الصفحة',
      'عرض تقييمات كل عاملة منفصلة',
      'تصفية العاملات حسب أعلى تقييم',
      'الشفافية: التقييم مرتبط بحجز مكتمل فقط',
      'نعمل على إضافة متوسط تقييم المنصة عند توفر بيانات كافية',
    ],
  ),
  _CatalogSection(
    title: 'الحجوزات',
    subtitle: 'إدارة الطلبات بسهولة',
    items: [
      'احجز الآن بضغطة زر واحدة',
      'تأكيد الحجز فوري خلال دقيقة',
      'اختر التاريخ والوقت المناسب',
      'إمكانية الإلغاء حتى 24 ساعة قبل',
      'تعديل الحجز في أي وقت',
      'تنبيهات قبل الموعد بـ24 و2 ساعة',
      'سجل الحجوزات السابقة والمستقبلة',
      'ملاحظات إضافية للخدمة الخاصة',
      'حجوزات متكررة: أسبوعياً أو شهرياً',
      'تأكيد دخول العاملة للمنزل',
    ],
  ),
  _CatalogSection(
    title: 'طرق الدفع',
    subtitle: 'خيارات دفع واضحة',
    items: [
      'الدفع نقداً عند استلام الخدمة',
      'إيصال رقمي بعد كل عملية دفع',
      'لا نطلب بيانات بطاقة داخل التطبيق',
      'سياسة إلغاء واضحة — مجانية حتى 24 ساعة قبل الموعد',
      'تعديل الحجز قبل الموعد بدون رسوم',
      'شفافية كاملة في تفاصيل السعر قبل التأكيد',
      'لا رسوم خفية على قيمة الخدمة',
      'دعم فريق الخدمة لأي استفسار عبر التطبيق',
    ],
  ),
  _CatalogSection(
    title: 'أنواع التنظيف',
    subtitle: 'خدمات مخصصة حسب المكان',
    items: [
      'تنظيف الفلل والبيوت',
      'تنظيف الشقق والأدوار',
      'تنظيف المكاتب والشركات',
      'تنظيف المدارس والمؤسسات',
      'تنظيف المحلات التجارية',
      'تنظيف الخزانات والصهاريج',
      'تنظيف الكنب والسجاد بالبخار',
      'تنظيف ما بعد الإصلاح والتجديد',
      'تنظيف المطاعم والمقاهي',
      'تنظيف العمائر السكنية',
    ],
  ),
  _CatalogSection(
    title: 'التحقق',
    subtitle: 'ما تثبته المنصة قبل نشر العاملة',
    items: [
      'بطاقة وطنية عراقية تُرفع من شاشة التحقق',
      'رقم الجوال يُتحقق منه بصيغة 07xxxxxxxxx',
      'سنوات الخبرة تُصرّح بها العاملة نفسها في ملفها',
      'التقييم لا يظهر إلا بعد حجز مكتمل',
      'إدارة المنصة تستطيع تعليق الحساب عند المخالفة',
      'يمكنك الإبلاغ عن أي سلوك مخالف من المحادثة',
      'ملف العاملة يعرض المدينة والصنف والسعر',
      'الحجوزات والرسائل محفوظة إلى حين حذف الحساب',
    ],
  ),
  _CatalogSection(
    title: 'المناطق',
    subtitle: 'التغطية الجغرافية',
    items: [
      'التغطية تُعرف من صفحة العاملة: مدينتها وأحياءها',
      'فلتر المدن يغطي مراكز المحافظات العراقية',
      'بغداد: الكرادة والمنصور وزيونة والدورة وغيرها',
      'البصرة والناصرية والعمارة',
      'النجف وكربلاء والديوانية والسماوة',
      'أربيل والسليمانية ودهوك',
      'الموصل وتكريت وبعقوبة والرمادي',
      'بحث داخل المدينة بالحي أو بالمنطقة',
    ],
  ),
  _CatalogSection(
    title: 'السياسات',
    subtitle: 'الخصوصية والإلغاء',
    items: [
      'لا تُشارك بياناتك إلا مع الطرف الآخر في الحجز',
      'الإلغاء مجاني حتى 24 ساعة قبل الموعد',
      'التقييم متاح بعد إتمام الحجز فقط',
      'الإبلاغ عن أي رسالة من داخل المحادثة',
      'بيانات الحساب تُحذف بحذف الحساب',
    ],
  ),
  _CatalogSection(
    title: 'الدعم',
    subtitle: 'التواصل معنا',
    items: [
      'البريد: servi.iq1@gmail.com',
      'مراجعة البلاغات خلال 24 ساعة',
      'حذف الحساب من الإعدادات أو بالبريد',
      'برنامج النقاط والحوافز',
    ],
  ),
];
