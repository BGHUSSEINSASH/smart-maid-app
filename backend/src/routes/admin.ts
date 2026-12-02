import { Router } from 'express';
import { z } from 'zod';
import { users, coupons, holidays, makeId, deleteUserData, persist } from '../store';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';
import { logAudit } from './audit';

const router = Router();

// كل مسارات /admin تتطلب مصادقة ودور admin
router.use(requireAuth);
router.use(requireRole('admin'));

// ── إدارة المستخدمين ─────────────────────────────────────────────

router.get('/users', (_req, res) => {
  res.json({
    users: users.map(u => ({
      id: u.id, name: u.name, email: u.email, role: u.role,
      isActive: !u.suspended,
    })),
  });
});

const suspendSchema = z.object({ reason: z.string().optional() });

router.patch('/users/:id/suspend', (req: AuthedRequest, res) => {
  const user = users.find(u => u.id === req.params.id);
  if (!user) { res.status(404).json({ message: 'المستخدم غير موجود' }); return; }
  const parsed = suspendSchema.safeParse(req.body ?? {});
  user.suspended = true;
  user.suspendReason = parsed.success ? parsed.data.reason : undefined;
  persist();
  logAudit('block', `إيقاف مستخدم: ${user.name}`, req.user?.id);
  res.json({ message: 'أُوقف الحساب', userId: user.id });
});

router.patch('/users/:id/activate', (req: AuthedRequest, res) => {
  const user = users.find(u => u.id === req.params.id);
  if (!user) { res.status(404).json({ message: 'المستخدم غير موجود' }); return; }
  user.suspended = false;
  user.suspendReason = undefined;
  persist();
  logAudit('unlock', `تفعيل مستخدم: ${user.name}`, req.user?.id);
  res.json({ message: 'أُعيد تفعيل الحساب', userId: user.id });
});

// حذف المستخدم يمسح كل بياناته المرتبطة أيضاً.
router.delete('/users/:id', (req: AuthedRequest, res) => {
  const user = users.find(u => u.id === req.params.id);
  if (!user) { res.status(404).json({ message: 'المستخدم غير موجود' }); return; }
  deleteUserData(user.id);
  logAudit('delete', `حذف مستخدم وبياناته: ${user.name}`, req.user?.id);
  res.json({ message: 'حُذف المستخدم' });
});

// ── إدارة العمولات ────────────────────────────────────────────────

// عمولة كل شركة (مخزّنة في الذاكرة)
const companyCommissions = new Map<string, number>();

router.get('/commissions', (_req, res) => {
  res.json({
    commissions: Object.fromEntries(companyCommissions),
    default: 0.20,
  });
});

const commissionSchema = z.object({
  companyId: z.string(),
  rate: z.number().min(0.01).max(0.50),
});

router.post('/commissions', (req, res) => {
  const parsed = commissionSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة', errors: parsed.error.flatten() });
    return;
  }
  companyCommissions.set(parsed.data.companyId, parsed.data.rate);
  res.json({ message: 'حُدّلت العمولة', ...parsed.data });
});

// ── إدارة الخصومات ────────────────────────────────────────────────
// تُكتب في coupons نفسه الذي يقرأه /offers/apply، وتُحفظ على القرص:
// كوبون لا يصل إلى شاشة الدفع لا معنى لوجوده.

router.get('/discounts', (_req, res) => {
  res.json({
    discounts: coupons.map((c) => ({
      id: c.code,
      code: c.code,
      title: c.title,
      discountPercent: c.discountPercent,
      minTotal: c.minTotal,
      firstBookingOnly: c.firstBookingOnly ?? false,
      maxUses: c.maxUses ?? 0,
      usedCount: c.usedCount ?? 0,
      isActive: c.isActive ?? true,
    })),
  });
});

const discountSchema = z.object({
  code: z.string().min(2).toUpperCase(),
  title: z.string().min(2),
  discountPercent: z.number().min(1).max(100),
  minTotal: z.number().min(0).default(0),
  maxUses: z.number().min(1).default(1000),
});

router.post('/discounts', (req: AuthedRequest, res) => {
  const parsed = discountSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة', errors: parsed.error.flatten() });
    return;
  }
  const existing = coupons.find((c) => c.code === parsed.data.code);
  if (existing) {
    res.status(409).json({ message: 'كود الخصم موجود مسبقاً' });
    return;
  }
  coupons.push({
    code: parsed.data.code,
    title: parsed.data.title,
    discountPercent: parsed.data.discountPercent,
    minTotal: parsed.data.minTotal,
    firstBookingOnly: false,
    isActive: true,
    maxUses: parsed.data.maxUses,
    usedCount: 0,
  });
  persist();
  logAudit('money', `إنشاء كوبون خصم: ${parsed.data.code}`, req.user?.id);
  res.status(201).json({
    discount: {
      id: parsed.data.code,
      code: parsed.data.code,
      title: parsed.data.title,
      discountPercent: parsed.data.discountPercent,
      minTotal: parsed.data.minTotal,
      maxUses: parsed.data.maxUses,
      usedCount: 0,
      isActive: true,
    },
  });
});

router.patch('/discounts/:id/toggle', (req, res) => {
  const d = coupons.find((x) => x.code === req.params.id);
  if (!d) { res.status(404).json({ message: 'العنصر غير موجود' }); return; }
  d.isActive = !(d.isActive ?? true);
  persist();
  res.json({ discount: { ...d, id: d.code, isActive: d.isActive } });
});

router.delete('/discounts/:id', (req: AuthedRequest, res) => {
  const idx = coupons.findIndex((x) => x.code === req.params.id);
  if (idx === -1) { res.status(404).json({ message: 'العنصر غير موجود' }); return; }
  const [removed] = coupons.splice(idx, 1);
  persist();
  logAudit('delete', `حذف كوبون خصم: ${removed.code}`, req.user?.id);
  res.json({ message: 'حُذف الكوبون' });
});

// ── إعدادات النظام ────────────────────────────────────────────────

const systemSettings = {
  defaultCommissionRate: 0.20,
  minWithdrawal: 50,
  maxCouponDiscount: 0.50,
  maintenanceMode: false,
  maintenanceMessage: 'التطبيق تحت الصيانة، نعود قريباً',
  loyaltyEnabled: true,
  referralEnabled: true,
};

router.get('/settings', (_req, res) => { res.json({ settings: systemSettings }); });

router.patch('/settings', (req, res) => {
  Object.assign(systemSettings, req.body);
  res.json({ settings: systemSettings });
});

// ── إدارة الشركات (إنشاء كامل من الإدارة) ─────────────────────────

interface AdminCompany {
  id: string;
  name: string;
  commercialRegNo: string;
  contactPerson: string;
  contactPhone: string;
  email: string;
  city: string;
  commissionRate: number;
  maxWorkers: number;
  plan: string;
  isPro: boolean;
  isActive: boolean;
}

const adminCompanies: AdminCompany[] = [];

router.get('/companies', (_req, res) => {
  res.json({ companies: adminCompanies });
});

const createCompanySchema = z.object({
  name: z.string().min(2),
  commercialRegNo: z.string().min(1),
  contactPerson: z.string().optional().default(''),
  contactPhone: z.string().optional().default(''),
  email: z.string().email().optional().or(z.literal('')),
  city: z.string().optional().default(''),
  commissionRate: z.number().min(0.01).max(0.50).default(0.20),
  maxWorkers: z.number().min(1).max(500).default(5),
  plan: z.enum(['basic', 'pro', 'enterprise']).default('basic'),
  isPro: z.boolean().default(false),
});

router.post('/companies', (req, res) => {
  const parsed = createCompanySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة', errors: parsed.error.flatten() });
    return;
  }
  const company: AdminCompany = {
    id: `co_${Date.now()}`,
    name: parsed.data.name,
    commercialRegNo: parsed.data.commercialRegNo,
    contactPerson: parsed.data.contactPerson,
    contactPhone: parsed.data.contactPhone,
    email: parsed.data.email || '',
    city: parsed.data.city,
    commissionRate: parsed.data.commissionRate,
    maxWorkers: parsed.data.maxWorkers,
    plan: parsed.data.plan,
    isPro: parsed.data.isPro,
    isActive: true,
  };
  adminCompanies.push(company);
  res.status(201).json({ company });
});

router.patch('/companies/:id', (req, res) => {
  const c = adminCompanies.find(x => x.id === req.params.id);
  if (!c) { res.status(404).json({ message: 'العنصر غير موجود' }); return; }
  Object.assign(c, req.body);
  res.json({ company: c });
});

router.delete('/companies/:id', (req, res) => {
  const idx = adminCompanies.findIndex(x => x.id === req.params.id);
  if (idx === -1) { res.status(404).json({ message: 'العنصر غير موجود' }); return; }
  adminCompanies.splice(idx, 1);
  res.json({ message: 'حُذفت الشركة' });
});

// ── أعلام الميزات (Feature Flags) ─────────────────────────────────

const featureFlags: Record<string, boolean> = {
  offers: true, loyalty: true, referral: true, wallet: true,
  subscriptions: true, compare: true, sos: true, chat: true, tips: true,
  customerSignup: true, workerSignup: true, companySignup: true,
  googleSignIn: true, appleSignIn: true,
  walletPayment: true, cardPayment: true,
};

router.get('/feature-flags', (_req, res) => {
  res.json({ flags: featureFlags });
});

router.patch('/feature-flags', (req, res) => {
  Object.assign(featureFlags, req.body);
  res.json({ flags: featureFlags });
});

// ── العطل الرسمية ─────────────────────────────────────────────────
// قائمة فارغة حالةٌ صحيحة: عطلة لم تُعلَن من الدولة لم تقع، فلا بذرة هنا
// ولا اسم محفوظ في الكود. التواريخ الهجرية تتغيّر برؤية الهلال كل سنة،
// وهذا هو سبب كونها محتوى إداريًا لا ثابتًا في التطبيق.

const holidaySchema = z.object({
  // ISO وحده: التاريخ يُقارن نصيًا مع أيّام منتقي الموعد، و«6/11» تاريخ مبهم.
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  name: z.string().min(2).max(80),
});

router.get('/holidays', (_req, res) => {
  res.json({
    holidays: [...holidays].sort((a, b) => a.date.localeCompare(b.date)),
  });
});

router.post('/holidays', (req: AuthedRequest, res) => {
  const parsed = holidaySchema.safeParse(req.body ?? {});
  if (!parsed.success) {
    res.status(400).json({
      message: 'بيانات غير صحيحة',
      errors: parsed.error.flatten(),
    });
    return;
  }
  const today = new Date().toISOString().slice(0, 10);
  if (parsed.data.date < today) {
    res.status(400).json({ message: 'لا تُضاف عطلة في الماضي' });
    return;
  }
  if (holidays.some((h) => h.date === parsed.data.date && h.name === parsed.data.name)) {
    res.status(409).json({ message: 'هذه العطلة مسجّلة لهذا التاريخ' });
    return;
  }
  const holiday = { id: makeId('h'), date: parsed.data.date, name: parsed.data.name };
  holidays.push(holiday);
  persist();
  logAudit(
    'content',
    `إضافة عطلة رسمية: ${holiday.name} في ${holiday.date}`,
    req.user?.id,
  );
  res.status(201).json({ holiday });
});

router.delete('/holidays/:id', (req: AuthedRequest, res) => {
  const index = holidays.findIndex((h) => h.id === req.params.id);
  if (index < 0) {
    res.status(404).json({ message: 'العطلة غير موجودة' });
    return;
  }
  const [removed] = holidays.splice(index, 1);
  persist();
  logAudit('content', `حذف عطلة رسمية: ${removed.name}`, req.user?.id);
  res.json({ message: 'حُذفت العطلة', id: removed.id });
});

export default router;
