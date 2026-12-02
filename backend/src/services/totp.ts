import { createHmac, randomBytes, timingSafeEqual } from 'crypto';

/** TOTP بدون مكتبات: HMAC-SHA256(seed, counter) — لكل 30 ثانية. */

export function generateTotpSecret(): string {
  return randomBytes(16).toString('base64').replace(/\W/g, '').slice(0, 32);
}

export function totpCode(seed: string): string {
  const counter = Math.floor(Date.now() / 1000 / 30);
  const buf = Buffer.alloc(8);
  buf.writeUInt32BE(Math.floor(counter / 2 ** 32), 0);
  buf.writeUInt32BE(counter % 2 ** 32, 4);
  const hmac = createHmac('sha256', Buffer.from(seed)).update(buf).digest();
  const offset = hmac[hmac.length - 1] & 0x0f;
  const binary =
    ((hmac[offset] & 0x7f) << 24) |
    ((hmac[offset + 1] & 0xff) << 16) |
    ((hmac[offset + 2] & 0xff) << 8) |
    (hmac[offset + 3] & 0xff);
  return (binary % 1_000_000).toString().padStart(6, '0');
}

export function safeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

export function generateRecoveryCodes(): string[] {
  const pool = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const codes = [];
  for (let i = 0; i < 4; i++) {
    let code = '';
    for (let j = 0; j < 5; j++) {
      code += pool[randomBytes(1)[0] % pool.length];
    }
    codes.push(code);
  }
  return codes;
}
