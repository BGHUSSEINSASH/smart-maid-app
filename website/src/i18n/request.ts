import { getRequestConfig } from 'next-intl/server';

// النصوص مكتوبة داخل المكوّنات مباشرة (ثنائية اللغة)، ولا يوجد أي
// استخدام لـ useTranslations — لذلك يبقى الكتالوج فارغاً عمداً.
export default getRequestConfig(async ({ requestLocale }) => {
  const locale = (await requestLocale) ?? 'ar';
  return { locale, messages: {} };
});
