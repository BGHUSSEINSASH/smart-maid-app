import type { Request, Response } from 'express';
import { createServer } from '../backend/src/app';
import { loadState } from '../backend/src/db';
import { applyRemoteSnapshot } from '../backend/src/store';

// Vercel serverless entrypoint — يعيد استخدام نفس تطبيق Express.
// يتم توجيه كل المسارات عبر vercel.json rewrite إلى هذه الدالة.

const app = createServer();

/**
 * كل نسخة serverless تبدأ فارغة. بدون تحميل قاعدة البيانات أولاً، أول
 * حفظ يكتب مجموعات فارغة فوق البيانات الحقيقية ويمحو كل الحسابات
 * والحجوزات. لذلك ننتظر التحميل قبل أول طلب، ونرفض الطلب (500) إن فشل
 * التحميل بدل أن نبدأ فارغين.
 */
let initPromise: Promise<void> | null = null;

function ensureInitialized(): Promise<void> {
  if (!initPromise) {
    initPromise = loadState()
      .then((snapshot) => {
        applyRemoteSnapshot(snapshot);
      })
      .catch((error) => {
        // eslint-disable-next-line no-console
        console.error('Failed to load database before serving:', error);
        initPromise = null;
        throw error;
      });
  }
  return initPromise;
}

export default async function handler(
  req: Request,
  res: Response,
): Promise<void> {
  try {
    await ensureInitialized();
  } catch {
    res
      .status(500)
      .json({ message: 'قاعدة البيانات غير متاحة الآن — أعد المحاولة' });
    return;
  }
  app(req, res);
}
