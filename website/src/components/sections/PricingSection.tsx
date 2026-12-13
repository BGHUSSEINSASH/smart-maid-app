"use client";
import { useLocale } from "next-intl";
import Icon from "../ui/Icon";

const DATA = {
  ar: {
    label: "الأسعار", title: "كيف تُسعَّر الخدمات",
    sub: "لا اشتراكات شهرية بعد — هذه هي التكاليف الفعلية التي تُطبَّق داخل التطبيق اليوم",
    cards: [
      {
        name: "كعميل", price: "0", unit: "د.ع", desc: "التصفح والتسجيل والمحادثة", popular: false,
        pts: ["لا رسوم على التسجيل أو البحث", "الدفع نقداً بعد إتمام الخدمة", "الكوبونات تخصم من قيمة الحجز", "فاتورة PDF لكل حجز"],
        cta: "حمّل التطبيق", href: "/download",
      },
      {
        name: "كعاملة", price: "20%", unit: "عمولة المنصة", desc: "تُخصم من كل حجز مكتمل", popular: true,
        pts: ["تستلم العاملة 80% من قيمة الحجز", "تسوية شهرية تُحسب من الحجوزات المكتملة", "الأسعار بالدينار العراقي أو الدولار حسب اختيارك", "التوثيق برقم البطاقة الوطنية قبل الظهور في البحث"],
        cta: "كيف تعمل العاملة؟", href: "/workers",
      },
      {
        name: "كشركة", price: "قريباً", unit: "", desc: "لوحة الشركات لم تُطلق بعد", popular: false,
        pts: ["تسجيل الشركة متاح عبر البريد", "إدارة الفريق والتقارير قيد التطوير", "لا يُطلب أي دفع مقابل نسخة الشركات حالياً"],
        cta: "تواصل معنا", href: "mailto:servi.iq1@gmail.com",
      },
    ],
    note: "العمولة قابلة للضبط من إعدادات الخادم، والمبلغ المحسوب يُخزَّن بالدولار ويُعرض بالدينار العراقي (1,320 د.ع لكل دولار) أو بالدولار حسب اختيارك.",
  },
  en: {
    label: "Pricing", title: "How services are priced",
    sub: "There are no monthly subscriptions yet — these are the costs actually applied in the app today",
    cards: [
      {
        name: "As a client", price: "0", unit: "IQD", desc: "Browsing, signup and chat", popular: false,
        pts: ["No fee to register or search", "Cash payment after the service is done", "Coupons discount the booking total", "A PDF invoice for each booking"],
        cta: "Get the app", href: "/download",
      },
      {
        name: "As a worker", price: "20%", unit: "platform fee", desc: "Deducted from each completed booking", popular: true,
        pts: ["The worker keeps 80% of the booking value", "Monthly settlement from completed bookings", "Amounts shown in Iraqi dinar or US dollar", "Verified by national ID number before appearing in search"],
        cta: "How workers join", href: "/workers",
      },
      {
        name: "As a company", price: "Soon", unit: "", desc: "The company dashboard is not released", popular: false,
        pts: ["Company registration by email", "Team management and reports under development", "Nothing to pay for the company edition right now"],
        cta: "Contact us", href: "mailto:servi.iq1@gmail.com",
      },
    ],
    note: "The commission is configurable on the server. Amounts are stored in US dollars and displayed in Iraqi dinar (1,320 IQD per USD) or in dollars, based on your choice.",
  },
};

export default function PricingSection() {
  const locale = useLocale();
  const ar = locale === "ar";
  const d = ar ? DATA.ar : DATA.en;

  return (
    <section id="pricing" className="section" style={{ background: "var(--bg)" }}>
      <div className="mx">
        <div style={{ textAlign: "center", marginBottom: "3rem" }}>
          <span className="badge badge-brand" style={{ marginBottom: "1rem" }}>
            <span className="pulse" />{d.label}
          </span>
          <h2 className="t-h1" style={{ color: "var(--text)", marginBottom: ".75rem" }}>{d.title}</h2>
          <p className="t-lead" style={{ maxWidth: 520, marginInline: "auto" }}>{d.sub}</p>
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "repeat(3,1fr)", gap: "1.5rem", alignItems: "start", maxWidth: 940, marginInline: "auto" }} className="plan-grid">
          <style>{`.plan-grid{@media(max-width:820px){grid-template-columns:1fr!important}}`}</style>
          {d.cards.map((plan, i) => (
            <div key={i} style={{
              borderRadius: 24, padding: "2rem", position: "relative",
              ...(plan.popular ? {
                background: "linear-gradient(160deg,var(--indigo) 0%,var(--brand-2) 100%)",
                boxShadow: "0 0 0 1px rgba(255,255,255,.15) inset, var(--shadow-brand)",
                transform: "scale(1.04)",
              } : {
                background: "var(--surface)", border: "1.5px solid var(--border)",
                boxShadow: "var(--shadow-sm)",
              }),
            }}>
              <div style={{ fontSize: ".72rem", fontWeight: 700, letterSpacing: ".06em", textTransform: "uppercase", color: plan.popular ? "rgba(255,255,255,.65)" : "var(--text-3)", marginBottom: ".5rem" }}>{plan.desc}</div>
              <h3 style={{ fontSize: "1.3rem", fontWeight: 900, color: plan.popular ? "#fff" : "var(--text)", marginBottom: ".75rem" }}>{plan.name}</h3>
              <div style={{ marginBottom: "1.5rem", display: "flex", alignItems: "baseline", gap: 4 }}>
                <span style={{ fontSize: "2.4rem", fontWeight: 900, color: plan.popular ? "#fff" : "var(--text)", lineHeight: 1 }}>{plan.price}</span>
                {plan.unit && <span style={{ fontSize: ".85rem", color: plan.popular ? "rgba(255,255,255,.6)" : "var(--text-2)" }}>{plan.unit}</span>}
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: ".6rem", marginBottom: "1.75rem" }}>
                {plan.pts.map((f, j) => (
                  <div key={j} style={{ display: "flex", alignItems: "flex-start", gap: 8, fontSize: ".875rem", color: plan.popular ? "rgba(255,255,255,.9)" : "var(--text-2)" }}>
                    <span style={{ flexShrink: 0, marginTop: 2, color: plan.popular ? "#a5f3fc" : "var(--indigo)", display: "inline-flex" }}>
                      <Icon name="check" size={14} strokeWidth={2.2} />
                    </span>{f}
                  </div>
                ))}
              </div>
              <a href={plan.href.startsWith("mailto:") ? plan.href : `/${locale}${plan.href}`} className="btn btn-primary" style={{ width: "100%", display: "flex", justifyContent: "center", padding: ".85rem", fontSize: ".9rem" }}>
                {plan.cta}
              </a>
            </div>
          ))}
        </div>

        <div style={{ textAlign: "center", marginTop: "2rem", padding: "1.25rem", borderRadius: 16, background: "var(--bg-alt)", border: "1px solid var(--border)", maxWidth: 640, marginInline: "auto" }}>
          <p style={{ fontSize: ".875rem", color: "var(--text-2)", lineHeight: 1.7 }}>{d.note}</p>
        </div>
      </div>
    </section>
  );
}
