import type { NextConfig } from "next";
import createNextIntlPlugin from "next-intl/plugin";

const withNextIntl = createNextIntlPlugin('./src/i18n/request.ts');

const nextConfig: NextConfig = {
  transpilePackages: ['three'],

  // السماح لـ Next.js بخدمة ملفات Flutter Web من /public/app/
  // بدون اعتراضها كـ routes
  async rewrites() {
    return [
      // روابط التطبيق الداخلية (/app/settings مثلاً) تصل إلى نفس النسخة:
      // ملفات public/app الحقيقية تُخدَم أولاً، وما لا يوجد له ملف يرجع index.html.
      { source: '/app', destination: '/app/index.html' },
      { source: '/app/:path*', destination: '/app/index.html' },
    ];
  },

  async headers() {
    return [
      {
        source: '/app/:path*',
        headers: [
          { key: 'Cross-Origin-Opener-Policy', value: 'same-origin' },
          { key: 'Cross-Origin-Embedder-Policy', value: 'require-corp' },
          { key: 'Cache-Control', value: 'public, max-age=0, must-revalidate' },
        ],
      },
    ];
  },
};

export default withNextIntl(nextConfig);

