import { Router } from 'express';
import { holidays } from '../store';

const router = Router();

/**
 * العطل الرسمية — تُقرأ علناً لأن منتقي الموعد يحتاجها قبل أي تسجيل،
 * وتُعدَّل من `/admin/holidays` بحساب إدارة فقط (مسارات admin.ts محصَّنة).
 *
 * القائمة قد تكون فارغة: هذا صحيح لا عطل. عطلة لم تُعلَن من الدولة لم تقع،
 * والتطبيق لا يخترعها ليعرض شيئًا على الشاشة.
 *
 * تُعاد كاملة دائماً بلا نافذة تاريخ: الإعلان يدوم بضع عشرة عطلة في السنة،
 * والتصفية من Server-to-Client كانت تجعل الكاش المحلي جزءاً من السنة فيتغيّر
 * ما يراه منتقي الموعد بحسب آخر شاشة زارها المستخدم.
 */
router.get('/', (_req, res) => {
  const list = [...holidays].sort((a, b) => a.date.localeCompare(b.date));
  res.json({ holidays: list, total: list.length });
});

export default router;
