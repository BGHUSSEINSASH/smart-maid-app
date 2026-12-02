"use client";
import { useLocale } from "next-intl";
import Icon, { type IconName } from "../ui/Icon";

const ITEMS_AR = [
  { icon:"sliders", t:"مفاتيح الميزات", d:"إيقاف أو تشغيل ميزات المنصة من الخادم دون نشر نسخة جديدة" },
  { icon:"wallet", t:"إدارة العمولات", d:"نسبة عامة للمنصة، وتخصيص قابل لكل شركة عند الحاجة" },
  { icon:"ticket", t:"كوبونات وخصومات", d:"إنشاء العرض، تحديد حدّه الأدنى، وتفعيله أو إيقافه" },
  { icon:"shield", t:"إدارة الحسابات", d:"تعليق أو تفعيل أو حذف أي حساب مع ذكر السبب" },
  { icon:"idCard", t:"مراجعة التوثيق", d:"قبول أو رفض رقم البطاقة الوطنية المُرسل من العاملة" },
  { icon:"building", t:"سجل الشركات", d:"إضافة وتحديث وحذف الشركات المسجّلة على المنصة" },
  { icon:"doc", t:"سجل تدقيق", d:"مراجعة العمليات الإدارية الحساسة حسب النوع" },
  { icon:"gear", t:"إعدادات النظام", d:"ضبط القيم العامة مثل نسبة العمولة ورسالة الصيانة" },
  { icon:"chart", t:"تقارير الأداء", d:"قيد التطوير — لم تُطلق لوحة الرسوم البيانية بعد" },
];

const ITEMS_EN = [
  { icon:"sliders", t:"Feature flags", d:"Turn platform features on or off from the server without a new release" },
  { icon:"wallet", t:"Commission control", d:"A global platform rate, with a per-company override when needed" },
  { icon:"ticket", t:"Coupons & discounts", d:"Create an offer, set its minimum, and enable or disable it" },
  { icon:"shield", t:"Account control", d:"Suspend, reactivate or delete any account with a stated reason" },
  { icon:"idCard", t:"Verification review", d:"Approve or reject the national ID number a worker submitted" },
  { icon:"building", t:"Company registry", d:"Add, update or remove companies registered on the platform" },
  { icon:"doc", t:"Audit trail", d:"Review sensitive administrative actions by type" },
  { icon:"gear", t:"System settings", d:"Adjust global values such as the commission rate and maintenance notice" },
  { icon:"chart", t:"Performance reports", d:"Under development — the charts dashboard is not released yet" },
];

export default function ControlSection() {
  const locale = useLocale();
  const ar = locale === "ar";
  const items = ar ? ITEMS_AR : ITEMS_EN;

  return (
    <section id="control" className="section" style={{ background:"var(--bg-alt)", position:"relative", overflow:"hidden" }}>
      <div className="divider" style={{ position:"absolute", top:0, left:0, right:0 }} />
      <div className="divider" style={{ position:"absolute", bottom:0, left:0, right:0 }} />

      <div className="mx">
        {/* Header */}
        <div style={{ display:"flex", flexDirection:"column", gap:"1.5rem", marginBottom:"clamp(2.5rem,5vw,4rem)" }}>
          <div>
            <span className="badge badge-brand" style={{ marginBottom:"1rem" }}>
              <span className="pulse" />{ar?"التحكم المركزي":"Central Control"}
            </span>
            <h2 className="t-h1" style={{ color:"var(--text)", marginBottom:".75rem" }}>
              {ar?"تحكم مركزي بكل شيء":"Full Central Control"}
            </h2>
            <p className="t-lead" style={{ maxWidth:560 }}>
              {ar?"صلاحيات الإدارة متاحة الآن عبر واجهات الخادم — أدوات الحسابات والعمولات والتوثيق تعمل، ولوحة الإدارة المرئية قيد التطوير":"Administrative powers are available today through the server API — account, commission and verification controls work, while the visual admin dashboard is still in development"}
            </p>
          </div>
          
          {/* Stats row */}
          <div style={{ display:"flex", flexWrap:"wrap", gap:"1.5rem" }}>
            {(ar
              ? [["8","أدوات إدارية على الخادم"],["4","أدوار مستخدم"],["قيد التطوير","لوحة الإدارة المرئية"]]
              : [["8","Server-side admin tools"],["4","User roles"],["In progress","Visual admin dashboard"]]
            ).map(([v,l]) => (
              <div key={l} style={{ padding:".75rem 1.25rem", borderRadius:14, border:"1.5px solid var(--indigo-m)", background:"var(--indigo-l)" }}>
                <div style={{ fontSize:"1.6rem", fontWeight:900, color:"var(--indigo)" }}>{v}</div>
                <div style={{ fontSize:".78rem", color:"var(--indigo)", fontWeight:600, marginTop:2 }}>{l}</div>
              </div>
            ))}
          </div>
        </div>

        {/* Grid */}
        <div style={{ display:"grid", gridTemplateColumns:"repeat(3,1fr)", gap:"1.25rem" }} className="control-grid">
          <style>{`.control-grid{@media(max-width:900px){grid-template-columns:repeat(2,1fr)!important}@media(max-width:560px){grid-template-columns:1fr!important}}`}</style>
          {items.map((item,i) => (
            <div key={i} className="card" style={{ padding:"1.5rem", display:"flex", alignItems:"flex-start", gap:"1rem" }}>
              <div style={{ width:46, height:46, borderRadius:12, background:"var(--indigo-l)", display:"flex", alignItems:"center", justifyContent:"center", flexShrink:0, color:"var(--indigo)" }}>
                <Icon name={item.icon as IconName} size={22} />
              </div>
              <div>
                <h3 style={{ fontSize:".95rem", fontWeight:800, color:"var(--text)", marginBottom:".35rem" }}>{item.t}</h3>
                <p style={{ fontSize:".82rem", color:"var(--text-2)", lineHeight:1.6 }}>{item.d}</p>
              </div>
            </div>
          ))}
        </div>

        {/* CTA */}
        <div style={{ textAlign:"center", marginTop:"3rem" }}>
          <a href={`/${locale}/app-demo`} className="btn btn-primary" style={{ padding:".9rem 2.5rem", fontSize:"1rem" }}>
            {ar?"معاينة تطبيق العميل":"Preview the client app"}
          </a>
        </div>
      </div>
    </section>
  );
}
