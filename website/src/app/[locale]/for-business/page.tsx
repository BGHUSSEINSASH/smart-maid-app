import type { Metadata } from "next";
import Navbar from "../../../components/layout/Navbar";
import Footer from "../../../components/layout/Footer";
import PricingSection from "../../../components/sections/PricingSection";
import ControlSection from "../../../components/sections/ControlSection";
import RolesSection from "../../../components/sections/RolesSection";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/for-business", {
    title: {
      ar: "للشركات — Servi",
      en: "For companies — Servi",
    },
    description: {
      ar: "واجهة الشركات قيد التطوير: تسجيل الشركة وإدارة العمولات والكوبونات والتوثيق متاحة اليوم على الخادم، ولوحة الفريق لم تُطلق بعد.",
      en: "The company dashboard is under development: company registration, commission and coupon control, and verification review exist server-side today, while the team dashboard is not released.",
    },
  });
}

export default async function BusinessPage({
  params,
}: {
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  const ar = locale !== "en";

  const banner = ar
    ? {
        title: "نسخة الشركات قيد التطوير",
        body: "ما يعمل اليوم: تسجيل الشركة على الخادم، ضبط العمولة، إدارة الكوبونات، ومراجعة توثيق العاملات. ما لم يُطلق بعد: لوحة الفريق، إسناد الطلبات للعاملات، وتقارير الإيرادات برسوم بيانية. لا نطلب أي دفع مقابل هذه النسخة.",
        cta: "راسلنا لتسجيل شركتك",
        href: "mailto:servi.iq1@gmail.com",
      }
    : {
        title: "The company edition is under development",
        body: "Working today: company registration on the server, commission configuration, coupon management, and worker verification review. Not released yet: the team dashboard, assigning requests to workers, and revenue charts. Nothing is charged for this edition.",
        cta: "Email us to register your company",
        href: "mailto:servi.iq1@gmail.com",
      };

  return (
    <>
      <Navbar />
      <div style={{ paddingTop: "5rem" }}>
        <div className="mx section" style={{ textAlign: "center" }}>
          <span className="badge badge-brand" style={{ marginBottom: "1rem", display: "inline-flex" }}>
            <span className="pulse" /> {ar ? "للشركات" : "For companies"}
          </span>
          <h1 className="t-h1" style={{ color: "var(--text)", marginBottom: ".75rem" }}>
            {ar ? "Servi للشركات" : "Servi for companies"}
          </h1>
          <p className="t-lead" style={{ maxWidth: 520, marginInline: "auto" }}>
            {ar
              ? "ما يمكن لمنصة إدارية أن تفعله اليوم على خوادمنا — وما زلنا نبنيه"
              : "What our platform can already do server-side — and what we are still building"}
          </p>
        </div>

        <div className="mx" style={{ marginBottom: "1rem" }}>
          <div
            style={{
              background: "var(--surface)",
              border: "1.5px solid var(--indigo-m)",
              borderRadius: 18,
              padding: "1.5rem",
              maxWidth: 760,
              marginInline: "auto",
              textAlign: "center",
            }}
          >
            <h2 style={{ fontSize: "1.05rem", fontWeight: 900, color: "var(--indigo)", marginBottom: ".6rem" }}>{banner.title}</h2>
            <p style={{ fontSize: ".9rem", color: "var(--text-2)", lineHeight: 1.8 }}>{banner.body}</p>
            <a href={banner.href} className="btn btn-primary" style={{ display: "inline-flex", marginTop: "1.25rem", padding: ".7rem 1.6rem", fontSize: ".9rem" }}>
              {banner.cta}
            </a>
          </div>
        </div>

        <ControlSection />
        <RolesSection />
        <PricingSection />
      </div>
      <Footer />
    </>
  );
}
