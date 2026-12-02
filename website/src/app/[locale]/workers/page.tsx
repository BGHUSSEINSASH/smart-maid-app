import type { Metadata } from "next";
import Navbar from "../../../components/layout/Navbar";
import Footer from "../../../components/layout/Footer";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/workers", {
    title: {
      ar: "للعاملات — كيف تعملين مع Servi",
      en: "For workers — how working with Servi works",
    },
    description: {
      ar: "قبولي أو رفضي الطلبات، ظغطي جدولك الأسبوعي وأيام إجازتك، وتابعي مستحقاتك بعد كل حجز مكتمل — التوثيق برقم البطاقة الوطنية.",
      en: "Accept or decline requests, keep your weekly schedule and leave days, and follow your dues after each completed booking — verified by national ID number.",
    },
  });
}

const T = {
  ar: {
    badge: "للعاملات",
    h1a: "عاملة في العراق؟",
    h1b: "عملك بمزاجك",
    lead: "سجّلي ملفك بمدينتك وأوقاتك المتاحة، واستقبلي طلبات من عملاء حقيقيين. العمولة 20% من قيمة الحجز المكتمل فقط، والباقي لك.",
    register: "حمّلي التطبيق للتسجيل",
    preview: "معاينة الواجهة",
    stepsTitle: "كيف تبدئين؟",
    stepsLead: "أربع خطوات من التسجيل إلى أول حجز",
    steps: [
      { t: "سجّلي بياناتك", d: "الاسم، المدينة، المهارات، وسعر الساعة أو المهمة" },
      { t: "التوثيق", d: "أرسلي رقم بطاقتك الوطنية (أحد عشر رقماً) للمراجعة" },
      { t: "استلمي الطلبات", d: "قبولي أو ارفضي كل طلب، وظّفي جدولك وإجازتك الأسبوعية" },
      { t: "تابعي مستحقاتك", d: "شاشة المستحقات تعرض الصافي بعد العمولة لكل شهر" },
    ],
    benefitsTitle: "ماذا يوفّر لك التطبيق؟",
    benefits: [
      { t: "80% من قيمة الحجز", d: "تُحسب العمولة على الحجوزات المكتملة فقط، من صافي المبلغ" },
      { t: "تحكم بوقتك", d: "جدول أسبوعي مع أيام إجازة، وأنتِ من يقبل أو يرفض الطلب" },
      { t: "ملفك في مدينتك", d: "يظهر ملفك في بحث المدينة المسجّلة في ملفك المهني" },
      { t: "تقييمات حقيقية", d: "العميل يقيّم بعد حجز مكتمل، والتقييم يظهر في ملفك" },
      { t: "أسعار بالدينار أو الدولار", d: "المبلغ محفوظ بالدولار ويُعرض بالدينار العراقي أو بالعكس حسب اختيار العميل" },
      { t: "دعم وحماية", d: "تذكرة دعم داخل التطبيق، وإمكانية حذف حسابك ببياناتك" },
    ],
    note: "التسوية المالية تُراجع من إدارة المنصة ولا تتم بتحويل بنكي آلي؛ شاشة المستحقات تعرض لك المبلغ الصافي لكل شهر.",
    ctaBottom: "ابدئي ملفك من التطبيق",
  },
  en: {
    badge: "For workers",
    h1a: "Working in Iraq?",
    h1b: "on your own terms",
    lead: "Create a profile with your city and available hours, and receive requests from real clients. The platform keeps 20% only of completed bookings — the rest is yours.",
    register: "Get the app to register",
    preview: "Preview the interface",
    stepsTitle: "How do you start?",
    stepsLead: "Four steps from signup to your first booking",
    steps: [
      { t: "Create your profile", d: "Name, city, skills, and your hourly or per-job price" },
      { t: "Verification", d: "Submit your Iraqi national ID number (eleven digits) for review" },
      { t: "Receive requests", d: "Accept or decline each one, and set your weekly schedule and leave days" },
      { t: "Track your dues", d: "The settlements screen shows the net amount after commission, per month" },
    ],
    benefitsTitle: "What does the app give you?",
    benefits: [
      { t: "80% of the booking value", d: "Commission applies only to completed bookings" },
      { t: "Control of your time", d: "A weekly schedule with leave days; you accept or decline requests" },
      { t: "Visibility in your city", d: "Your profile appears in searches for the city in your profile" },
      { t: "Real reviews", d: "Clients rate only after a completed booking, and it shows on your profile" },
      { t: "Dinar or dollar pricing", d: "Amounts are stored in US dollars and displayed in Iraqi dinar, or the other way round" },
      { t: "Support and protection", d: "In-app support tickets, and you can delete your account and data" },
    ],
    note: "Settlements are reviewed by the platform team and are not an automatic bank transfer; the settlements screen shows your net amount each month.",
    ctaBottom: "Start your profile from the app",
  },
};

export default async function WorkersPage({
  params,
}: {
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  const t = locale === "en" ? T.en : T.ar;

  return (
    <>
      <Navbar />
      <div style={{ paddingTop: "4.5rem" }}>
        {/* Hero */}
        <section style={{ background: "linear-gradient(160deg,#0B0918 0%,#1C1640 50%,#0d1426 100%)", display: "flex", alignItems: "center", padding: "clamp(4rem,9vw,7rem) 0 clamp(3.5rem,7vw,5rem)", position: "relative", overflow: "hidden" }}>
          <div style={{ position: "absolute", inset: 0, backgroundImage: "radial-gradient(circle, rgba(79,70,229,.15) 1px, transparent 1px)", backgroundSize: "28px 28px", opacity: .5 }} />
          <div style={{ position: "absolute", width: 500, height: 500, borderRadius: "50%", background: "rgba(6,182,212,.15)", filter: "blur(100px)", top: "50%", left: "50%", transform: "translate(-50%,-50%)" }} />
          <div className="mx" style={{ position: "relative", zIndex: 2 }}>
            <div style={{ maxWidth: 640, marginInline: "auto", textAlign: "center", display: "flex", flexDirection: "column", gap: "1.5rem" }}>
              <span className="badge badge-dark" style={{ alignSelf: "center" }}>
                <span className="pulse" style={{ background: "#a5f3fc" }} /> {t.badge}
              </span>
              <h1 className="t-hero" style={{ color: "#fff" }}>
                {t.h1a}<br />
                <span style={{ background: "linear-gradient(135deg,#818cf8,#67e8f9)", WebkitBackgroundClip: "text", WebkitTextFillColor: "transparent", backgroundClip: "text" }}>{t.h1b}</span>
              </h1>
              <p style={{ color: "rgba(255,255,255,.65)", fontSize: "1.1rem", lineHeight: 1.75 }}>{t.lead}</p>
              <div style={{ display: "flex", gap: 12, flexWrap: "wrap", justifyContent: "center" }}>
                <a href={`/${locale}/download`} className="btn btn-primary" style={{ padding: ".9rem 2rem", fontSize: "1rem" }}>
                  {t.register}
                </a>
                <a href={`/${locale}/app-demo`} className="btn btn-dark" style={{ padding: ".9rem 2rem", fontSize: "1rem" }}>
                  {t.preview}
                </a>
              </div>
            </div>
          </div>
        </section>

        {/* Steps */}
        <section className="section" style={{ background: "var(--bg)" }}>
          <div className="mx">
            <div style={{ textAlign: "center", marginBottom: "clamp(2.5rem,5vw,4rem)" }}>
              <h2 className="t-h1" style={{ color: "var(--text)", marginBottom: ".75rem" }}>{t.stepsTitle}</h2>
              <p className="t-lead" style={{ maxWidth: 480, marginInline: "auto" }}>{t.stepsLead}</p>
            </div>
            <div style={{ display: "grid", gridTemplateColumns: "repeat(4,1fr)", gap: "1.5rem" }} className="worker-steps">
              <style>{`.worker-steps{@media(max-width:900px){grid-template-columns:repeat(2,1fr)!important}@media(max-width:520px){grid-template-columns:1fr!important}}`}</style>
              {t.steps.map((s, i) => (
                <div key={i} className="card" style={{ padding: "1.75rem 1.5rem", textAlign: "center" }}>
                  <div style={{ fontSize: "2.2rem", fontWeight: 900, background: "linear-gradient(135deg,var(--indigo-m),var(--cyan-m))", WebkitBackgroundClip: "text", WebkitTextFillColor: "transparent", backgroundClip: "text", opacity: .6, marginBottom: ".5rem" }}>{String(i + 1)}</div>
                  <h3 style={{ fontSize: "1rem", fontWeight: 800, color: "var(--text)", marginBottom: ".5rem" }}>{s.t}</h3>
                  <p style={{ fontSize: ".83rem", color: "var(--text-2)", lineHeight: 1.65 }}>{s.d}</p>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* Benefits */}
        <section className="section" style={{ background: "var(--bg-alt)", position: "relative" }}>
          <div className="divider" style={{ position: "absolute", top: 0, left: 0, right: 0 }} />
          <div className="mx">
            <h2 className="t-h1" style={{ color: "var(--text)", marginBottom: "2.5rem", textAlign: "center" }}>{t.benefitsTitle}</h2>
            <div style={{ display: "grid", gridTemplateColumns: "repeat(2,1fr)", gap: "1.25rem" }} className="worker-benefits">
              <style>{`.worker-benefits{@media(max-width:640px){grid-template-columns:1fr!important}}`}</style>
              {t.benefits.map((b, i) => (
                <div key={i} className="card" style={{ padding: "1.5rem", display: "flex", alignItems: "flex-start", gap: "1rem" }}>
                  <div style={{ width: 10, height: 10, borderRadius: "50%", background: "var(--grad-brand)", marginTop: 6, flexShrink: 0 }} />
                  <div>
                    <h3 style={{ fontSize: ".95rem", fontWeight: 800, color: "var(--text)", marginBottom: ".35rem" }}>{b.t}</h3>
                    <p style={{ fontSize: ".82rem", color: "var(--text-2)", lineHeight: 1.6 }}>{b.d}</p>
                  </div>
                </div>
              ))}
            </div>
            <p style={{ textAlign: "center", marginTop: "2rem", fontSize: ".85rem", color: "var(--text-3)", maxWidth: 620, marginInline: "auto", lineHeight: 1.7 }}>
              {t.note}
            </p>
            <div style={{ textAlign: "center", marginTop: "2rem" }}>
              <a href={`/${locale}/download`} className="btn btn-primary" style={{ padding: ".9rem 2.5rem", fontSize: "1rem" }}>
                {t.ctaBottom}
              </a>
            </div>
          </div>
        </section>
      </div>
      <Footer />
    </>
  );
}
