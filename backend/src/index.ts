import dotenv from 'dotenv';
import { createServer } from './app';
import { flushWrites, isPostgres, loadState } from './db';
import { applyRemoteSnapshot } from './store';

dotenv.config();

const port = Number(process.env.PORT ?? 4000);

// رفض الإقلاع بدون سرّ JWT في الإنتاج — الأمان أهم من التشغيل.
if (process.env.NODE_ENV === 'production' && !process.env.JWT_SECRET) {
  // eslint-disable-next-line no-console
  console.error(
    'FATAL: JWT_SECRET is not set. Refusing to start in production.',
  );
  process.exit(1);
}

async function main(): Promise<void> {
  if (isPostgres) {
    // تحميل البيانات من قاعدة البيانات قبل فتح المنفذ — أي طلب يرى نفس الحسابات.
    const snapshot = await loadState();
    applyRemoteSnapshot(snapshot);
    // eslint-disable-next-line no-console
    console.log('PostgreSQL loaded: accounts, bookings, chats and tickets restored.');
  }

  const server = createServer();
  const httpServer = server.listen(port, () => {
    // eslint-disable-next-line no-console
    console.log(
      `API listening on http://localhost:${port} (${isPostgres ? 'PostgreSQL' : 'local JSON dev'})`,
    );
  });

  // إغلاق نظيف: انتظار كل الكتابات المعلّقة قبل إنهاء العملية.
  const shutdown = async () => {
    await flushWrites();
    httpServer.close(() => process.exit(0));
  };
  process.on('SIGTERM', () => void shutdown());
  process.on('SIGINT', () => void shutdown());
}

void main();
