import type { Metadata } from "next";

export const SITE_URL = "https://smartmaid-website.vercel.app";

type Lang = "ar" | "en";

export function localeUrl(locale: string, path: string) {
  return `${SITE_URL}/${locale}${path}`;
}

export function pageMeta(
  locale: string,
  path: string,
  content: {
    title: Record<Lang, string>;
    description: Record<Lang, string>;
    noIndex?: boolean;
  },
): Metadata {
  const lang = (locale === "en" ? "en" : "ar") as Lang;
  const url = localeUrl(lang, path);
  return {
    title: content.title[lang],
    description: content.description[lang],
    ...(content.noIndex ? { robots: { index: false, follow: false } } : null),
    alternates: {
      canonical: url,
      languages: { ar: localeUrl("ar", path), en: localeUrl("en", path) },
    },
    openGraph: {
      url,
      title: content.title[lang],
      description: content.description[lang],
      locale: lang === "ar" ? "ar_IQ" : "en_US",
    },
  };
}
