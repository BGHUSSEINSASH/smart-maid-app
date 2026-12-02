import type { Metadata } from "next";
import { pageMeta } from "../../../lib/pageMeta";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  return pageMeta(locale, "/app-demo", {
    title: { ar: "معاينة التطبيق في المتصفح", en: "In-browser app preview" },
    description: {
      ar: "جرّب واجهة Servi — البحث والحجز والمحادثة والفواتير — مباشرة من المتصفح.",
      en: "Try the Servi interface — search, booking, chat and invoices — directly in your browser.",
    },
    noIndex: true,
  });
}

export default function AppDemoLayout({ children }: { children: React.ReactNode }) {
  return children;
}
