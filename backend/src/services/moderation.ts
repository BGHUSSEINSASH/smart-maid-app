import { blocks, workers } from '../store';

/**
 * أدوات مراقبة المحتوى (Apple 1.2 / Play UGC):
 * - فلتر كلمات أساسي يُطبَّق على الرسائل والتقييمات قبل الحفظ.
 * - فحص الحظر بين مستخدمَين.
 */

// قائمة أساسية قابلة للتوسيع عبر متغير بيئة BLOCKED_WORDS (مفصولة بفواصل).
const defaultWords = [
  'كلب',
  'حمار',
  'غبي',
  'idiot',
  'stupid',
  'damn',
  'fuck',
  'shit',
  'bitch',
  'asshole',
];

const envWords = (process.env.BLOCKED_WORDS ?? '')
  .split(',')
  .map((w) => w.trim().toLowerCase())
  .filter(Boolean);

const blockedWords = [...defaultWords, ...envWords];

/** يستبدل الكلمات المحظورة بنجوم، ويحافظ على بقية النص. */
export function filterText(raw: string): string {
  let out = raw;
  for (const word of blockedWords) {
    if (!word) continue;
    const escaped = word.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    out = out.replace(
      new RegExp(escaped, 'gi'),
      '*'.repeat(Math.max(3, word.length)),
    );
  }
  return out;
}

/** هل الحظر قائم بين المستخدمَين بأي اتجاه؟ */
export function isBlocked(a: string, b: string): boolean {
  return blocks.some(
    (bl) =>
      (bl.blockerId === a && bl.blockedId === b) ||
      (bl.blockerId === b && bl.blockedId === a),
  );
}

/** معرف صاحب ملف العاملة المرتبط بمستخدم، أو العكس. */
export function workerUserId(workerId: string): string | undefined {
  return workers.find((w) => w.id === workerId)?.userId;
}
