"use client";
import { useLocale } from "next-intl";
import Icon, { type IconName } from "../ui/Icon";

const ITEMS_AR = [
  { i:"shieldKey", t:"اتصالات مشفّرة", d:"كل الطلبات تجري عبر HTTPS، وكلمة المرور تُخزَّن مُجزّأة ولا تُحفظ كنص" },
  { i:"idCard", t:"توثيق الهوية", d:"رقم البطاقة الوطنية يُرسَل للخادم ويُراجَع قبل ظهور العاملة في البحث" },
  { i:"cash", t:"الدفع بعد الخدمة", d:"لا يستحق الدفع إلا بعد تسجيل الحجز كمكتمل داخل التطبيق" },
  { i:"lock", t:"قفل التطبيق برمز PIN", d:"رمز سري محفوظ في تخزين آمن على الجهاز نفسه" },
  { i:"doc", t:"سجل تدقيق كامل", d:"العمليات الحساسة تُسجَّل وتُراجَع من الإدارة" },
  { i:"shield", t:"تحكم بحسابك", d:"حظر مستخدم، فتح تذكرة دعم، أو حذف الحساب وكل بياناته نهائياً" },
];

const ITEMS_EN = [
  { i:"shieldKey", t:"Encrypted transport", d:"All requests run over HTTPS; passwords are stored hashed, never as plain text" },
  { i:"idCard", t:"Identity verification", d:"The Iraqi national ID number is sent to the server and reviewed before a worker appears in search" },
  { i:"cash", t:"Pay after the service", d:"Payment is only due once the booking is marked completed in the app" },
  { i:"lock", t:"PIN app lock", d:"A passcode kept in secure device storage" },
  { i:"doc", t:"Audit trail", d:"Sensitive actions are logged and reviewable by the platform team" },
  { i:"shield", t:"Control of your account", d:"Block a user, open a support ticket, or delete the account and all its data" },
];

export default function SecuritySection() {
  const locale = useLocale();
  const ar = locale === "ar";
  const items = ar ? ITEMS_AR : ITEMS_EN;

  return (
    <section id="security" className="section" style={{ background:"#060513", position:"relative", overflow:"hidden" }}>
      <div style={{ position:"absolute", inset:0, backgroundImage:"radial-gradient(circle, rgba(79,70,229,.15) 1px, transparent 1px)", backgroundSize:"28px 28px", opacity:.5 }} />
      <div style={{ position:"absolute", width:700, height:700, borderRadius:"50%", background:"rgba(79,70,229,.18)", filter:"blur(100px)", top:"50%", left:"50%", transform:"translate(-50%,-50%)", pointerEvents:"none" }} />
      <div style={{ position:"absolute", width:300, height:300, borderRadius:"50%", background:"rgba(6,182,212,.1)", filter:"blur(80px)", top:"20%", right:"10%", pointerEvents:"none" }} />

      <div className="mx" style={{ position:"relative", zIndex:2 }}>
        <div style={{ textAlign:"center", marginBottom:"clamp(2.5rem,5vw,4rem)" }}>
          <span className="badge badge-dark" style={{ marginBottom:"1rem" }}>
            <span className="pulse" style={{ background:"#c7d2fe" }} />
            {ar?"الأمان والخصوصية":"Security & Privacy"}
          </span>
          <h2 className="t-h1" style={{ color:"#fff", marginBottom:".75rem" }}>
            {ar?"أمانك ليس خياراً":"Security is not optional"}
          </h2>
          <p style={{ color:"rgba(255,255,255,.55)", fontSize:"1.05rem", maxWidth:480, marginInline:"auto" }}>
            {ar?"بُنيت المنصة على أعلى معايير الحماية والأمان الرقمي":"Built on the highest standards of digital protection and security"}
          </p>
        </div>

        <div style={{ display:"grid", gridTemplateColumns:"repeat(3,1fr)", gap:"1.25rem" }} className="sec-grid">
          <style>{`.sec-grid{@media(max-width:900px){grid-template-columns:repeat(2,1fr)!important}@media(max-width:560px){grid-template-columns:1fr!important}}`}</style>
          {items.map((item,i) => (
            <div key={i} style={{ padding:"1.75rem 1.5rem", borderRadius:20, textAlign:"center", background:"rgba(255,255,255,.04)", border:"1px solid rgba(255,255,255,.08)", backdropFilter:"blur(12px)", transition:"all .25s", cursor:"default" }}
              onMouseEnter={e=>{const el=e.currentTarget as HTMLDivElement;el.style.background="rgba(79,70,229,.12)";el.style.borderColor="rgba(79,70,229,.35)";el.style.transform="translateY(-4px)";}}
              onMouseLeave={e=>{const el=e.currentTarget as HTMLDivElement;el.style.background="rgba(255,255,255,.04)";el.style.borderColor="rgba(255,255,255,.08)";el.style.transform="translateY(0)";}}>
              <div style={{ display:"flex", justifyContent:"center", marginBottom:"1rem", color:"#a5b4fc" }}>
                <Icon name={item.i as IconName} size={34} strokeWidth={1.4} />
              </div>
              <h3 style={{ fontSize:"1rem", fontWeight:800, color:"#fff", marginBottom:".6rem" }}>{item.t}</h3>
              <p style={{ fontSize:".83rem", color:"rgba(255,255,255,.45)", lineHeight:1.65 }}>{item.d}</p>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
