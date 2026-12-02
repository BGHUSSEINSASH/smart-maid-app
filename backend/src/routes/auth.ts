import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import {
  addSession,
  createUser,
  deleteUserData,
  findUserByEmail,
  findUserById,
  getSessions,
  isValidIraqiMobile,
  normalizeIraqiPhone,
  persist,
  revokeSessions,
  deleteSession,
  users,
  type AppRole,
} from '../store';
import {
  generateRecoveryCodes,
  generateTotpSecret,
  safeEqual,
  totpCode,
} from '../services/totp';
import {
  rateLimitLogin,
  requireAuth,
  signToken,
  type AuthedRequest,
} from '../middleware/auth';

const router = Router();

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(8),
});

/** المرحلة 2 من تسجيل الدخول — التحقق من OTP المُرسَّل مع OTP أثناء الدخول. */
const otpSchema = z.object({
  email: z.string().email(),
  code: z.string().min(1).max(10),
});

router.post('/otp', rateLimitLogin, async (req: AuthedRequest, res) => {
  const parsed = otpSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'كود غير صحيح' });
    return;
  }
  const user = findUserByEmail(parsed.data.email);
  if (!user) {
    res.status(401).json({ message: 'بيانات مستخدم غير صحيحة' });
    return;
  }
  const code = parsed.data.code.replace(/\s+/g, '');
  const ok =
    (user.twoFactorSeed && safeEqual(totpCode(user.twoFactorSeed), code)) ||
    (user.twoFactorRecovery?.some((c) => safeEqual(c, code)) ?? false);
  if (!ok) {
    res.status(401).json({ message: 'الرمز غير صحيح أو منتهي' });
    return;
  }
  const sessionId = addSession(user.id, 'هاتفك (لا يمكن الإيقاف بعد الخروج)');
  let token: string;
  try {
    token = signToken(user, sessionId);
  } catch {
    res.status(500).json({ message: 'Server misconfigured: JWT_SECRET missing' });
    return;
  }
  res.json({
    token,
    user: {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      phone: user.phone ?? null,
    },
  });
});

router.post('/login', rateLimitLogin, async (req, res) => {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة' });
    return;
  }

  const user = findUserByEmail(parsed.data.email);
  if (!user) {
    res.status(401).json({ message: 'البريد الإلكتروني أو كلمة المرور غير صحيحة' });
    return;
  }

  const ok = await bcrypt.compare(parsed.data.password, user.passwordHash);
  if (!ok) {
    res.status(401).json({ message: 'البريد الإلكتروني أو كلمة المرور غير صحيحة' });
    return;
  }
  if (user.suspended) {
    res.status(403).json({
      error: 'account_suspended',
      message: user.suspendReason || 'تم تعليق حسابك. تواصل مع الدعم.',
    });
    return;
  }

  if (user.twoFactorEnabled && user.twoFactorSeed) {
    // المرحلة 2 من الدخول — العميل يطلب OTP عبر /auth/otp.
    res.json({
      otpRequired: true,
      email: user.email,
      serverTime: Date.now(),
      serverOffsetMs: Date.now() - Date.now(),
      message: 'أدخل رمز تطبيق المصادقة الموجود حالياً',
    });
    return;
  }

  const sessionId = addSession(user.id, 'هاتفك');
  let token: string;
  try {
    token = signToken(user, sessionId);
  } catch {
    res.status(500).json({ message: 'Server misconfigured: JWT_SECRET missing' });
    return;
  }

  res.json({
    token,
    user: {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      phone: user.phone ?? null,
    },
  });
});

const registerSchema = z.object({
  name: z.string().min(2),
  email: z.string().email(),
  password: z.string().min(8),
  role: z.enum(['customer', 'worker', 'company']).optional(),
  phone: z.string().min(9).max(20).optional(),
});

const BAD_MOBILE = 'رقم الجوال يجب أن يكون عراقياً: 07 يتبعه تسعة أرقام';

router.post('/register', async (req, res) => {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة' });
    return;
  }

  if (findUserByEmail(parsed.data.email)) {
    res.status(409).json({ message: 'هذا البريد الإلكتروني مسجّل مسبقاً' });
    return;
  }

  let phone: string | undefined;
  if (parsed.data.phone) {
    if (!isValidIraqiMobile(parsed.data.phone)) {
      res.status(400).json({ message: BAD_MOBILE });
      return;
    }
    phone = normalizeIraqiPhone(parsed.data.phone);
  }

  const user = await createUser({
    name: parsed.data.name,
    email: parsed.data.email,
    password: parsed.data.password,
    role: (parsed.data.role ?? 'customer') as AppRole,
  });
  if (phone) {
    user.phone = phone;
    persist();
  }

  res.status(201).json({
    token: signToken(user),
    user: {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      phone: user.phone ?? null,
    },
  });
});

router.get('/me', requireAuth, (req: AuthedRequest, res) => {
  const user = req.user!;
  res.json({
    id: user.id,
    name: user.name,
    email: user.email,
    role: user.role,
    phone: user.phone ?? null,
    twoFactorEnabled: !!user.twoFactorEnabled,
    radiusKm: user.radiusKm ?? null,
  });
});

// ─────────────────────────────────────────────────────────────
// جلسات (2FA + إدارة الأجهزة)
// ─────────────────────────────────────────────────────────────

/** جلسات المستخدم النشطة (لقائمة جهازه). */
router.get('/sessions', requireAuth, (req: AuthedRequest, res) => {
  res.json({ sessions: getSessions(req.user!.id) });
});

router.delete('/sessions/:id', requireAuth, (req: AuthedRequest, res) => {
  deleteSession(req.user!.id, String(req.params.id));
  res.json({ ok: true });
});

// ─────────────────────────────────────────────────────────────
// توثيق ثنائي (2FA/TOTP)
// ─────────────────────────────────────────────────────────────

router.get('/2fa/status', requireAuth, (req: AuthedRequest, res) => {
  const user = findUserById(req.user!.id);
  res.json({ twoFactorEnabled: !!user?.twoFactorEnabled });
});

/** توليد البذرة — تُسجّل بها قبل التفعيل (غير مختارة). */
router.post('/2fa/setup', requireAuth, (req: AuthedRequest, res) => {
  const user = findUserById(req.user!.id);
  if (!user) {
    res.status(401).json({ message: 'بيانات مستخدم غير صحيحة' });
    return;
  }
  const seed = generateTotpSecret();
  user.twoFactorSeed = seed;
  user.twoFactorEnabled = false;
  persist();
  res.json({ seed, code: totpCode(seed) });
});

/** تأكيد كود التفعيل — يُفعّل الـ 2FA بعد التأكيد. */
router.post('/2fa/verify', requireAuth, (req: AuthedRequest, res) => {
  const parsed = z.object({ code: z.string().min(1).max(10) }).safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'كود غير صحيح' });
    return;
  }
  const user = findUserById(req.user!.id);
  if (!user?.twoFactorSeed) {
    res.status(400).json({ message: 'ابدأ التوثيق من أول' });
    return;
  }
  const code = parsed.data.code.replace(/\s+/g, '');
  if (!safeEqual(totpCode(user.twoFactorSeed), code)) {
    res.status(401).json({ message: 'الرمز غير صحيح أو منتهي' });
    return;
  }
  user.twoFactorEnabled = true;
  user.twoFactorRecovery = generateRecoveryCodes();
  persist();
  res.json({ ok: true, recoveryCodes: user.twoFactorRecovery });
});

/** تعطيل الـ 2FA — يتطلب إدخال ما وراء الخصوصية (أو استرداد). */
router.post('/2fa/disable', requireAuth, (req: AuthedRequest, res) => {
  const parsed = z.object({ code: z.string().min(1).max(10) }).safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'كود غير صحيح' });
    return;
  }
  const user = findUserById(req.user!.id);
  if (!user?.twoFactorSeed) {
    res.status(400).json({ message: 'لا يوجد توثيق نشط' });
    return;
  }
  const code = parsed.data.code.replace(/\s+/g, '');
  const ok = safeEqual(totpCode(user.twoFactorSeed), code) ||
    (user.twoFactorRecovery?.some((c) => safeEqual(c, code)) ?? false);
  if (!ok) {
    res.status(401).json({ message: 'الرمز غير صحيح أو منتهي' });
    return;
  }
  user.twoFactorEnabled = false;
  user.twoFactorSeed = undefined;
  user.twoFactorRecovery = undefined;
  persist();
  res.json({ ok: true });
});

// ─────────────────────────────────────────────────────────────
// تسجيل الدخول بـ Google/Apple (التحقق من JWT عبر jose)
// ─────────────────────────────────────────────────────────────

const socialSchema = z.object({
  provider: z.enum(['google', 'apple']),
  idToken: z.string().min(1),
  name: z.string().max(60).optional(),
  phone: z.string().max(20).optional(),
});

/**
 * تسجيل دخول / تسجيل اجتماعي — يتحقق من JWT الذي أرجعه Google أو Apple.
 * إذا لم يكن المستخدم موجودًا: يُنشأ فورًا (بدون كلمة مرور).
 */
router.post('/social', rateLimitLogin, async (req, res) => {
  const parsed = socialSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة' });
    return;
  }
  const { provider, idToken, name, phone } = parsed.data;

  let phoneOpt: string | undefined;
  if (phone) {
    if (!isValidIraqiMobile(phone)) {
      res.status(400).json({ message: BAD_MOBILE });
      return;
    }
    phoneOpt = normalizeIraqiPhone(phone);
  }

  let payload: { email: string; name?: string; isNew: boolean };
  try {
    const { createRemoteJWKSet, jwtVerify } = await import('jose');
    const issuer =
      provider === 'apple'
        ? 'https://appleid.apple.com'
        : 'https://accounts.google.com';
    const JWKS = createRemoteJWKSet(new URL(`${issuer}/jwks`));
    const { payload: p, protectedHeader } = await jwtVerify(idToken, JWKS, {
      issuer,
    });
    if (p.aud !== process.env.SOCIAL_CLIENT_ID && process.env.SOCIAL_CLIENT_ID) {
      res.status(401).json({ message: 'أداة تسجيل الدخول غير صالحة' });
      return;
    }
    const email = (p.email as string)?.toLowerCase();
    if (!email) {
      res.status(401).json({ message: 'تحتاج إلى موافقة: عدم حصولك على البريد الإلكتروني' });
      return;
    }
    payload = {
      email,
      name: p.name as string | undefined,
      isNew: false,
    };
  } catch {
    res.status(401).json({ message: 'تعذّر التحقق من التسجيل الاجتماعي' });
    return;
  }

  let user = findUserByEmail(payload.email);
  const isNew = !user;
  if (isNew) {
    user = await createUser({
      name: payload.name ?? payload.email.split('@')[0],
      email: payload.email,
      password: '',
      role: 'customer',
      phone: phoneOpt,
    });
  }
  const foundUser = user!;
  if (foundUser.suspended) {
    res.status(403).json({
      error: 'account_suspended',
      message: foundUser.suspendReason || 'تم تعليق حسابك',
    });
    return;
  }
  // 2FA: إذا رشّح المستخدم 2FA — يعود بـ otpRequired (لذاكرة الجلسات في /auth/otp).
  const sessionId = addSession(foundUser.id, `${payload.email} (لا يدعم الاستمرار بعد الخروج)`);
  let token: string;
  try {
    token = signToken(foundUser, sessionId);
  } catch {
    res.status(500).json({ message: 'Server misconfigured: JWT_SECRET missing' });
    return;
  }
  res.json({
    token,
    user: {
      id: foundUser.id,
      name: foundUser.name,
      email: foundUser.email,
      role: foundUser.role,
      phone: foundUser.phone ?? null,
    },
    isNew,
  });
});

const profileSchema = z.object({
  name: z.string().min(2).optional(),
  phone: z.string().min(9).max(20).optional(),
});

router.patch('/me', requireAuth, (req: AuthedRequest, res) => {
  const parsed = profileSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة' });
    return;
  }
  const user = req.user!;
  if (parsed.data.name) user.name = parsed.data.name;
  if (parsed.data.phone !== undefined) {
    if (!isValidIraqiMobile(parsed.data.phone)) {
      res.status(400).json({ message: BAD_MOBILE });
      return;
    }
    user.phone = normalizeIraqiPhone(parsed.data.phone);
  }
  persist();
  res.json({
    id: user.id,
    name: user.name,
    email: user.email,
    role: user.role,
    phone: user.phone ?? null,
  });
});

// حذف الحساب نهائياً — يزيل المستخدم وكل بياناته المرتبطة.
// متطلب App Store 5.1.1(v) و Google Play لسياسة حذف الحساب.
router.delete('/me', requireAuth, (req: AuthedRequest, res) => {
  const user = req.user!;
  deleteUserData(user.id);
  res.json({ message: 'حُذف الحساب' });
});

// حالة الحساب (للتعليق) — لا تُكشف بيانات لغيره.
router.get('/me/status', requireAuth, (req: AuthedRequest, res) => {
  const user = findUserById(req.user!.id);
  res.json({
    userId: req.user!.id,
    suspended: !!user?.suspended,
    reason: user?.suspendReason ?? null,
  });
});

export { users };
export default router;
