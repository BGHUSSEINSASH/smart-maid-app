import type { Metadata } from "next";
import { pageMeta } from "../../lib/pageMeta";
import Navbar from "../../components/layout/Navbar";
import Footer from "../../components/layout/Footer";
import HeroSection from "../../components/sections/HeroSection";
import FeaturesSection from "../../components/sections/FeaturesSection";
import HowItWorksSection from "../../components/sections/HowItWorksSection";
import RolesSection from "../../components/sections/RolesSection";
import SecuritySection from "../../components/sections/SecuritySection";
import DownloadSection from "../../components/sections/DownloadSection";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "", {
    title: {
      ar: "Servi — حجز خدمات منزلية في العراق",
      en: "Servi — home service booking in Iraq",
    },
    description: {
      ar: "احجز عاملة تنظيف أو رعاية أطفال أو طبخ في بغداد والمدن العراقية، بسعر واضح قبل الحجز ودفع بعد إتمام الخدمة.",
      en: "Book cleaning, childcare or cooking help in Baghdad and other Iraqi cities, with a clear price before booking and payment after the service.",
    },
  });
}

export default function HomePage() {
  return (
    <>
      <Navbar />
      <HeroSection />
      <FeaturesSection />
      <HowItWorksSection />
      <RolesSection />
      <SecuritySection />
      <DownloadSection />
      <Footer />
    </>
  );
}
