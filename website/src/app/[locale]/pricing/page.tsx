import type { Metadata } from "next";
import Navbar from "../../../components/layout/Navbar";
import Footer from "../../../components/layout/Footer";
import PricingSection from "../../../components/sections/PricingSection";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/pricing", {
    title: {
      ar: "الأسعار والعمولات — Servi",
      en: "Pricing and fees — Servi",
    },
    description: {
      ar: "لا اشتراكات شهرية: العميل يدفع بعد إتمام الخدمة، والمنصة تخصم 20% من قيمة الحجز المكتمل، والأسعار بالدينار العراقي أو الدولار.",
      en: "No monthly subscriptions: clients pay after the service, the platform keeps 20% of a completed booking, and prices are in Iraqi dinar or US dollars.",
    },
  });
}

const FAQ = {
  ar: [
    ["هل أحتاج بطاقة دفع؟", "لا. الدفع نقداً بعد إتمام الخدمة داخل العراق. دعم البطاقات يُفعَّل فقط عند ربط بوابة دفع معتمدة، وتُعلَن حالته من الخادم."],
    ["بأي عملة تُعرض الأسعار؟", "الدينار العراقي افتراضياً بسعر 1,320 د.ع لكل دولار، ويمكنك التبديل إلى الدولار من إعدادات التطبيق. المبلغ المحفوظ واحد."],
    ["كم تأخذ المنصة من العاملة؟", "عمولة 20% من قيمة الحجز المكتمل (قابلة للضبط من إعدادات الخادم)، وتبقى 80% للعاملة."],
    ["كيف أعرف أن العاملة موثّقة؟", "ترفق العاملة رقم بطاقتها الوطنية، ويبقى ملفها بانتظار موافقة الإدارة قبل أن يظهر في نتائج البحث."],
    ["هل يمكنني حذف حسابي؟", "نعم، من إعدادات التطبيق، ويُحذف الحساب مع بياناته المرتبطة على الخادم."],
    ["هل يوجد إصدار آيفون؟", "نسخة أندرويد (APK) متاحة للتنزيل الآن، ولم يُنشر إصدار iOS بعد."],
  ],
  en: [
    ["Do I need a payment card?", "No. Payment is cash after the service inside Iraq. Card support is enabled only once an approved gateway is connected, and its status is reported by the server."],
    ["Which currency are prices shown in?", "Iraqi dinar by default at 1,320 IQD per USD, switchable to US dollars in settings. The stored amount stays the same."],
    ["What does the platform take from a worker?", "A 20% commission on each completed booking (configurable server-side); the worker keeps 80%."],
    ["How do I know a worker is verified?", "The worker submits her national ID number, and the profile stays pending admin approval until it appears in search results."],
    ["Can I delete my account?", "Yes, from app settings — the account and its linked data are removed from the server."],
    ["Is there an iPhone build?", "An Android APK is available to download now; an iOS build has not been published."],
  ],
};

export default async function PricingPage({
  params,
}: {
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  const ar = locale === "ar";
  const items = ar ? FAQ.ar : FAQ.en;

  return (
    <>
      <Navbar />
      <div style={{ paddingTop: "5rem" }}>
        <PricingSection />
        <section style={{ maxWidth: 820, margin: "0 auto", padding: "0 var(--px) 4rem" }}>
          <h2 style={{ textAlign: "center", fontSize: "1.6rem", fontWeight: 900, marginBottom: 28, color: "var(--text)" }}>
            {ar ? "أسئلة شائعة" : "Common questions"}
          </h2>
          <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
            {items.map(([q, a]) => (
              <details
                key={q}
                style={{
                  background: "var(--surface)",
                  border: "1px solid var(--border)",
                  borderRadius: 14,
                  padding: "1rem 1.25rem",
                }}
              >
                <summary style={{ cursor: "pointer", fontWeight: 800, fontSize: ".95rem", color: "var(--text)" }}>{q}</summary>
                <p style={{ marginTop: 8, fontSize: ".9rem", lineHeight: 1.8, color: "var(--text-2)" }}>{a}</p>
              </details>
            ))}
          </div>
        </section>
      </div>
      <Footer />
    </>
  );
}
