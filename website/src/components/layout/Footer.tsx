"use client";
import { useLocale } from "next-intl";
import { useTheme } from "../../lib/theme";

export default function Footer() {
  const locale = useLocale();
  const { theme } = useTheme();
  const ar = locale === "ar";

  const cols = ar
    ? [
        { t: "المنتج", ls: [["المميزات", `/${locale}/features`], ["كيف يعمل", `/${locale}/features#how`], ["تحميل", `/${locale}/download`]] },
        { t: "الشركة", ls: [["للعاملات", `/${locale}/workers`], ["للشركات", `/${locale}/for-business`], ["اتصل بنا", "mailto:servi.iq1@gmail.com"]] },
        { t: "قانوني", ls: [["الشروط والأحكام", `/${locale}/terms`], ["سياسة الخصوصية", `/${locale}/privacy`]] },
      ]
    : [
        { t: "Product", ls: [["Features", `/${locale}/features`], ["How it works", `/${locale}/features#how`], ["Download", `/${locale}/download`]] },
        { t: "Company", ls: [["For workers", `/${locale}/workers`], ["For business", `/${locale}/for-business`], ["Contact", "mailto:servi.iq1@gmail.com"]] },
        { t: "Legal", ls: [["Terms & Conditions", `/${locale}/terms`], ["Privacy Policy", `/${locale}/privacy`]] },
      ];

  return (
    <footer style={{ background: "var(--bg)", borderTop: "1px solid var(--border)", paddingTop: "4rem", paddingBottom: "2rem" }}>
      <div className="mx">
        <div style={{ display: "grid", gridTemplateColumns: "2fr 1fr 1fr 1fr", gap: "3rem", marginBottom: "3rem" }} className="footer-g">
          <style>{`.footer-g { @media(max-width:800px){ grid-template-columns:1fr 1fr!important } @media(max-width:500px){ grid-template-columns:1fr!important } }`}</style>

          {/* Brand */}
          <div>
            <div style={{ display: "flex", alignItems: "center", gap: 10, marginBottom: "1rem" }}>
              <img src="/logo.png" width={40} height={40} alt="Servi"
                style={{ borderRadius: 11, boxShadow: "0 2px 12px rgba(11,9,24,.18)" }} />
              <span style={{ fontWeight: 900, fontSize: "1.05rem" }}>
                {ar ? "Servi" : "Servi"}
              </span>
            </div>
            <p style={{ fontSize: ".875rem", color: "var(--text-2)", maxWidth: 240, lineHeight: 1.75 }}>
              {ar ? "خدمات منزلية احترافية بلمسة واحدة." : "Professional home services in one tap."}
            </p>
            {/* Contacts — روابط حقيقية فقط */}
            <div style={{ display: "flex", gap: 8, marginTop: "1.25rem" }}>
              {[
                ["GitHub", "https://github.com/BGHUSSEINSASH/smartmaid-app", "M12 .5C5.65.5.5 5.65.5 12c0 5.08 3.29 9.39 7.86 10.91.58.11.79-.25.79-.56v-2c-3.2.7-3.88-1.54-3.88-1.54-.53-1.34-1.29-1.7-1.29-1.7-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.77 2.7 1.26 3.36.96.1-.75.4-1.26.73-1.55-2.55-.29-5.24-1.28-5.24-5.68 0-1.26.45-2.28 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.18 1.18a11 11 0 015.79 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.24 2.76.12 3.05.74.81 1.18 1.83 1.18 3.09 0 4.41-2.69 5.38-5.25 5.67.41.35.78 1.05.78 2.12v3.15c0 .31.21.68.8.56A10.52 10.52 0 0023.5 12C23.5 5.65 18.35.5 12 .5z"],
                ["البريد", "mailto:servi.iq1@gmail.com", "M2 4h20v16H2zm2 2v.4l8 5.2 8-5.2V6z"],
              ].map(([label, href, d]) => (
                <a key={label} href={href} aria-label={label} title={label} style={{ width: 34, height: 34, borderRadius: 9, border: "1.5px solid var(--border)", display: "flex", alignItems: "center", justifyContent: "center", color: "var(--text-3)", textDecoration: "none", transition: "all .2s" }}
                  onMouseEnter={e => { (e.currentTarget as HTMLAnchorElement).style.borderColor = "var(--indigo)"; (e.currentTarget as HTMLAnchorElement).style.color = "var(--indigo)"; }}
                  onMouseLeave={e => { (e.currentTarget as HTMLAnchorElement).style.borderColor = "var(--border)"; (e.currentTarget as HTMLAnchorElement).style.color = "var(--text-3)"; }}>
                  <svg width="15" height="15" fill="currentColor" viewBox="0 0 24 24"><path d={d} /></svg>
                </a>
              ))}
            </div>
          </div>

          {cols.map(col => (
            <div key={col.t}>
              <h4 style={{ fontWeight: 800, fontSize: ".875rem", color: "var(--text)", marginBottom: "1rem" }}>{col.t}</h4>
              <div style={{ display: "flex", flexDirection: "column", gap: ".55rem" }}>
                {col.ls.map(([label, href]) => (
                  <a key={label} href={href} style={{ fontSize: ".85rem", color: "var(--text-3)", textDecoration: "none", transition: "color .15s" }}
                    onMouseEnter={e => (e.currentTarget as HTMLAnchorElement).style.color = "var(--indigo)"}
                    onMouseLeave={e => (e.currentTarget as HTMLAnchorElement).style.color = "var(--text-3)"}>
                    {label}
                  </a>
                ))}
              </div>
            </div>
          ))}
        </div>

        {/* Bottom bar */}
        <div className="divider" style={{ marginBottom: "1.5rem" }} />
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", flexWrap: "wrap", gap: 12, fontSize: ".8rem", color: "var(--text-3)" }}>
          <span>© {new Date().getFullYear()} Servi — {ar ? "جميع الحقوق محفوظة" : "All rights reserved"}</span>
          <div style={{ display: "flex", gap: "1.25rem" }}>
            <a href={`/${locale}/terms`} style={{ color: "var(--text-3)", textDecoration: "none" }}>{ar ? "الشروط" : "Terms"}</a>
            <a href={`/${locale}/privacy`} style={{ color: "var(--text-3)", textDecoration: "none" }}>{ar ? "الخصوصية" : "Privacy"}</a>
            <a href="mailto:servi.iq1@gmail.com" style={{ color: "var(--text-3)", textDecoration: "none" }}>{ar ? "الدعم" : "Support"}</a>
          </div>
        </div>
      </div>
    </footer>
  );
}
