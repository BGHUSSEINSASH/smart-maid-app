import type { MetadataRoute } from "next";
import { localeUrl } from "../lib/pageMeta";

const LOCALES = ["ar", "en"] as const;
const PATHS = [
  "",
  "/features",
  "/pricing",
  "/workers",
  "/for-business",
  "/download",
  "/privacy",
  "/terms",
] as const;

export default function sitemap(): MetadataRoute.Sitemap {
  const lastModified = new Date();
  return LOCALES.flatMap((locale) =>
    PATHS.map((path) => ({
      url: localeUrl(locale, path),
      lastModified,
      changeFrequency: path === "" ? ("weekly" as const) : ("monthly" as const),
      priority: path === "" ? 1 : 0.6,
    })),
  );
}
