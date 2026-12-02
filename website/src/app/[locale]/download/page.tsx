import type { Metadata } from "next";
import Navbar from "../../../components/layout/Navbar";
import Footer from "../../../components/layout/Footer";
import DownloadSection from "../../../components/sections/DownloadSection";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/download", {
    title: {
      ar: "تحميل التطبيق — Servi",
      en: "Download the app — Servi",
    },
    description: {
      ar: "نسخة أندرويد (APK) متاحة للتنزيل من مستودع المشروع، وإصدار iOS لم يُنشر بعد.",
      en: "The Android APK is available from the project repository; an iOS build has not been published.",
    },
  });
}

export default function DownloadPage() {
  return (
    <>
      <Navbar />
      <div style={{ paddingTop:"5rem", minHeight:"100dvh" }}>
        <DownloadSection />
      </div>
      <Footer />
    </>
  );
}
