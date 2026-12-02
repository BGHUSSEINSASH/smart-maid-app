import type { Metadata } from "next";
import Navbar from "../../../components/layout/Navbar";
import Footer from "../../../components/layout/Footer";
import FeaturesSection from "../../../components/sections/FeaturesSection";
import HowItWorksSection from "../../../components/sections/HowItWorksSection";
import SecuritySection from "../../../components/sections/SecuritySection";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/features", {
    title: {
      ar: "المميزات — ما يفعله تطبيق Servi اليوم",
      en: "Features — what the Servi app does today",
    },
    description: {
      ar: "حجز بسعر واضح، طلب يصل للعاملة، محادثة داخل الحجز، دفع بعد إتمام الخدمة، فواتير PDF، وتقييمات بعد الحجز المكتمل.",
      en: "Booking with a clear price, requests that reach the worker, in-booking chat, payment after the service, PDF invoices, and reviews after a completed booking.",
    },
  });
}

export default async function FeaturesPage({
  params,
}: {
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  const ar = locale !== "en";

  return (
    <>
      <Navbar />
      <div style={{ paddingTop: "5rem" }}>
        <div className="mx section-sm" style={{ textAlign: "center" }}>
          <span className="badge badge-brand" style={{ marginBottom: "1rem", display: "inline-flex" }}>
            <span className="pulse" /> {ar ? "المميزات" : "Features"}
          </span>
          <h1 className="t-h1" style={{ color: "var(--text)", marginBottom: ".75rem" }}>
            {ar ? "ما يقدّمه التطبيق" : "What the app offers"}
          </h1>
          <p className="t-lead" style={{ maxWidth: 520, marginInline: "auto" }}>
            {ar
              ? "من الحجز والسعر الواضح إلى المحادثة والفاتورة والتوثيق — ما يعمل في التطبيق اليوم"
              : "From booking and clear pricing to chat, invoices and verification — what actually works in the app today"}
          </p>
        </div>
        <FeaturesSection />
        <HowItWorksSection />
        <SecuritySection />
      </div>
      <Footer />
    </>
  );
}
