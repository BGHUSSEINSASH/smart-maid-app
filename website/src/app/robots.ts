import type { MetadataRoute } from "next";

const SITE_URL = "https://smartmaid-website.vercel.app";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        allow: "/",
        disallow: ["/ar/app-demo", "/en/app-demo"],
      },
      // الذكاء الاصطناعي لا يُدرَّب على نصوصنا دون إذن صريح.
      {
        userAgent: ["GPTBot", "ClaudeBot", "ccbot", "Google-Extended"],
        disallow: "/",
      },
    ],
    sitemap: `${SITE_URL}/sitemap.xml`,
    host: SITE_URL,
  };
}
