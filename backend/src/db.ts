import { Pool } from 'pg';
import fs from 'fs';
import path from 'path';

/**
 * طبقة PostgreSQL — تُحمّل كل البيانات في الذاكرة عند الإقلاع، وتكتب
 * التغييرات عند كل persist(). الواجهة المتزامنة تبقى كما هي حتى لا تتغير
 * نقاط الاستدعاء في المسارات.
 *
 * الكتابة على مستوى المجموعة: تُكتب فقط المجموعات التي تغيّرت فعلاً، حتى
 * لا تدهس نسخة serverless أخرى بيانات لم تلمسها.
 *
 * إن لم يُضبط DATABASE_URL: يعمل التطبيق على ملف JSON محلي (تطوير فقط).
 */
const databaseUrl = process.env.DATABASE_URL ?? '';
export const isPostgres = databaseUrl.trim().length > 0;

const pool = isPostgres
  ? new Pool({
      connectionString: databaseUrl,
      ssl: process.env.PGSSLMODE === 'disable' ? false : { rejectUnauthorized: false },
      max: 5,
      idleTimeoutMillis: 30000,
    })
  : null;

export type Snapshot = Record<string, unknown>;

/** آخر نسخة معروفة لكل مجموعة في قاعدة البيانات (JSON) — لكشف التغيّر. */
const lastSaved = new Map<string, string>();

/** إنشاء الجداول إن لم تكن موجودة (مجموعة نصية + بيانات JSON). */
async function ensureSchema(): Promise<void> {
  if (!pool) return;
  await pool.query(`
    CREATE TABLE IF NOT EXISTS app_state (
      collection TEXT PRIMARY KEY,
      payload   JSONB NOT NULL DEFAULT '[]'::jsonb,
      updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
    )
  `);
}

/** تحميل كل المجموعات من قاعدة البيانات إلى خريطة تُعيدها الدولة. */
export async function loadState(): Promise<Record<string, unknown> | null> {
  if (!pool) return null;
  await ensureSchema();
  const res = await pool.query<{ collection: string; payload: unknown }>(
    'SELECT collection, payload FROM app_state',
  );
  const out: Snapshot = {};
  lastSaved.clear();
  for (const row of res.rows) {
    out[row.collection] = row.payload;
    lastSaved.set(row.collection, JSON.stringify(row.payload));
  }
  return out;
}

/** كتابة المجموعات المتغيّرة فقط في معاملة واحدة. */
async function saveChanged(changed: Array<[string, string]>): Promise<void> {
  if (!pool || changed.length === 0) return;
  await ensureSchema();
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    for (const [collection, payload] of changed) {
      await client.query(
        `INSERT INTO app_state (collection, payload, updated_at)
         VALUES ($1, $2::jsonb, now())
         ON CONFLICT (collection) DO UPDATE
           SET payload = EXCLUDED.payload, updated_at = now()`,
        [collection, payload],
      );
    }
    await client.query('COMMIT');
  } catch (e) {
    await client.query('ROLLBACK');
    throw e;
  } finally {
    client.release();
  }
}

/** انتظار كل الكتابات المعلّقة — يُستدعى قبل إرسال الاستجابة. */
let writeChain: Promise<void> = Promise.resolve();

export function queuePersist(build: () => unknown): void {
  const snapshot = build() as Record<string, unknown>;

  if (!pool) {
    // التطوير المحلي: ملف JSON كما كان.
    try {
      const dataFile =
        process.env.DATA_FILE ?? path.join(process.cwd(), 'data', 'db.json');
      fs.mkdirSync(path.dirname(dataFile), { recursive: true });
      fs.writeFileSync(`${dataFile}.tmp`, JSON.stringify(snapshot, null, 2), 'utf8');
      fs.renameSync(`${dataFile}.tmp`, dataFile);
    } catch (e) {
      // eslint-disable-next-line no-console
      console.error('Failed to persist database to file:', e);
    }
    return;
  }

  // نحسب التغيّر الآن (وقت الاستدعاء) لا وقت التنفيذ، ثم نكتب المتغيّر فقط.
  const changed: Array<[string, string]> = [];
  for (const [collection, payload] of Object.entries(snapshot)) {
    const json = JSON.stringify(payload);
    if (lastSaved.get(collection) !== json) changed.push([collection, json]);
  }
  if (changed.length === 0) return;

  // تحديث متفائل حتى تُقارن الكتابات التالية بالنسخة الجديدة.
  for (const [collection, json] of changed) lastSaved.set(collection, json);

  writeChain = writeChain.then(async () => {
    try {
      await saveChanged(changed);
    } catch (e) {
      // فشل الكتابة: نُزيل التخزين المتفائل حتى يُعاد المحاولة لاحقاً.
      for (const [collection] of changed) lastSaved.delete(collection);
      // eslint-disable-next-line no-console
      console.error('Failed to persist database to PostgreSQL:', e);
    }
  });
}

export async function flushWrites(): Promise<void> {
  await writeChain;
}

export async function closeDb(): Promise<void> {
  if (pool) await pool.end();
}
