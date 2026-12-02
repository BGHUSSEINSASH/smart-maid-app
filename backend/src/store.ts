import fs from 'fs';
import path from 'path';
import bcrypt from 'bcryptjs';
import { queuePersist } from './db';

/// المرجع الجغرافي — مطابق لـ lib/data/iraq.dart في التطبيق.
/// أي إضافة مدينة هنا يجب أن تصل إلى التطبيق في نفس الطلب حتى لا يختلف
/// الفلتر عن بيانات الخادم.
export const CITIES = [
  'بغداد',
  'البصرة',
  'الموصل',
  'أربيل',
  'النجف',
  'كربلاء',
  'السليمانية',
  'كركوك',
  'الناصرية',
  'الحلة',
  'العمارة',
  'السماوة',
  'الديوانية',
  'الكوت',
  'تكريت',
  'بعقوبة',
  'الرمادي',
  'الفلوجة',
  'دهوك',
] as const;

export const DEFAULT_CITY = 'بغداد';

/**
 * تطبيع اسم المكان — نسخة مطابقة لـ `normalizeCity` في `lib/data/iraq.dart`.
 * الهدف الوحيد: `بغداد - الكرادة` و`بغداد` و`الكرادة`/`كرادة` تتطابق.
 */
export function normalizeCity(value: string): string {
  let v = value.trim().toLowerCase();
  v = v.replace(/[\u064B-\u0652\u0640]/g, '');
  v = v.replace(/[\s\-–—,،./]+/g, ' ');
  v = v.replace(/أ/g, 'ا').replace(/إ/g, 'ا').replace(/آ/g, 'ا');
  v = v.replace(/ؤ/g, 'و').replace(/ئ/g, 'ي').replace(/ة/g, 'ه');
  v = v.replace(/^ال/, '');
  return v.trim();
}

/** يذكر النص مدينة من `CITIES`؟ يعيدها بكتابتها الرسمية. */
export function cityIn(value: string): string | null {
  const hay = normalizeCity(value);
  for (const c of CITIES) {
    if (hay.includes(normalizeCity(c))) return c;
  }
  return null;
}

const IRAQI_MOBILE = /^07\d{9}$/;

/**
 * `+964 770 123 4567` و`009647701234567` و`07701234567` تصل إلى الصيغة
 * نفسها. نسخة مطابقة لـ `normalizeIraqiPhone` في `lib/data/iraq.dart`.
 */
export function normalizeIraqiPhone(raw: string): string {
  const digits = raw.replace(/\D/g, '');
  if (digits.startsWith('00964')) return `0${digits.slice(5)}`;
  if (digits.startsWith('964') && digits.length > 11) return `0${digits.slice(3)}`;
  return digits;
}

export function isValidIraqiMobile(raw: string): boolean {
  return IRAQI_MOBILE.test(normalizeIraqiPhone(raw));
}

export type AppRole = 'customer' | 'worker' | 'admin' | 'company';

export type KycStatus = 'pending' | 'approved' | 'rejected';

export interface KycRecord {
  /** رقم البطاقة الوطنية مقنّعاً — لا يُخزَّن الرقم الكامل ولا يُرسل للواجهة. */
  nationalIdMasked: string;
  status: KycStatus;
  submittedAt: string;
}

export interface User {
  id: string;
  name: string;
  email: string;
  role: AppRole;
  passwordHash: string;
  phone?: string;
  suspended?: boolean;
  suspendReason?: string;
  kyc?: KycRecord;
  /** قيمة GPS الحالية (خط العرض, خط الطول) — "كل المحللين" قريبة. */
  location?: string;
  /** نطاق البحث الجغرافي للحالي (عاملة / عميل) بالكيلومترات. */
  radiusKm?: number;
  /** 2FA — بصمة TOTP خاضعة للنوع, ورموز الاسترداد. */
  twoFactorEnabled?: boolean;
  twoFactorSeed?: string;
  twoFactorRecovery?: string[];
  /** الجلسات النشطة (الجهازان) — يُحذف عند الخروج. */
  sessions: Array<{ id: string; deviceName: string; createdAt: string }>;
  createdAt: string;
}

export interface Worker {
  id: string;
  userId?: string;
  name: string;
  city: string;
  category: string;
  experienceYears: number;
  hourlyRate: number;
  bio: string;
  available: boolean;
  /** أيام إجازة معلنة (ISO dates) — تُحفظ على الخادم (X5). */
  leaveDates?: string[];
  /** تاريخ GPS (خط العرض/الطول) — "كل المحللين" قريبة. */
  location?: string;
  verified?: boolean;
}

export interface Booking {
  id: string;
  userId: string;
  workerId: string;
  contractType: 'hourly' | 'daily' | 'weekly' | 'monthly';
  hours: number;
  scheduledFor: string;
  addressId?: string;
  notes?: string;
  total: number;
  /** الكوبون المطبَّق على الخادم ونسبته — `total` بعد الخصم لا قبله. */
  couponCode?: string;
  discountPercent?: number;
  paymentMethod: 'cash' | 'card';
  status:
    | 'pending'
    | 'accepted'
    | 'in_progress'
    | 'rejected'
    | 'completed'
    | 'cancelled';
  paymentStatus: 'unpaid' | 'paid' | 'refunded';
  paymentIntentId?: string;
  /** كود يُعرض للعميل وحده وتُدخله العاملة عند إنهاء الخدمة. */
  completionCode?: string;
  /** وقت آخر تغيير للموعد — يدل العاملة على أن الموعد ليس كما قبلته. */
  rescheduledAt?: string;
  createdAt: string;
}

export interface ChatMessage {
  id: string;
  bookingId: string;
  senderId: string;
  body: string;
  createdAt: string;
}

export interface WalletTransaction {
  id: string;
  userId: string;
  title: string;
  amount: number;
  type: 'topup' | 'payment' | 'withdrawal' | 'earning' | 'refund';
  createdAt: string;
}

export interface LoyaltyRecord {
  points: number;
  history: { title: string; points: number; at: string }[];
}

export interface Coupon {
  code: string;
  title: string;
  discountPercent: number;
  minTotal: number;
  firstBookingOnly?: boolean;
  // الحقول الاختيارية للتخزين المؤقت — كوبونات المنصة الثابتة لا تستخدمها.
  isActive?: boolean;
  maxUses?: number;
  usedCount?: number;
}

export interface LoyaltyCoupon {
  code: string;
  userId: string;
  discountPercent: number;
  minTotal: number;
  used: boolean;
  createdAt: string;
}

export interface Review {
  id: string;
  workerId: string;
  userId: string;
  bookingId: string;
  rating: number;
  comment: string;
  createdAt: string;
}

export interface Address {
  id: string;
  userId: string;
  label: string;
  city: string;
  details: string;
  isDefault: boolean;
  // العنوان العراقي المُهيكَل: قضاء/حيّ/شارع/زقاق + علامة دالة.
  district?: string;
  street?: string;
  alley?: string;
  landmark?: string;
  /** إحداثيات من بحث الخرائط — يختارها العميل لمعاينة أقرب مقدّمي خدمة. */
  lat?: number;
  lon?: number;
}

/**
 * عطلة رسمية — التاريخ بصيغة `YYYY-MM-DD` والاسم كما يكتبه الإداري.
 *
 * لا بذرة هنا عمدًا: عطل العراق مزيجٌ من تواريخ ميلادية ثابتة وأعياد هجرية
 * تتغيّر برؤية الهلال وقرارات مجلس الوزراء كل سنة. أي قائمة مضمّنة في الكود
 * تكون تخمينًا لسنة معينة، فتُعطِّل حجزًا في يوم عمل أو تفتح حجزًا في يوم عطلة.
 * القائمة كلها تُنشأ من لوحة الإدارة وتُخزَّن مع بقية البيانات.
 */
export interface Holiday {
  id: string;
  date: string;
  name: string;
}

/** تذكرة دعم — تُرسل للخادم ولا تبقى على الهاتف فقط (X4). */
export interface SupportTicketRecord {
  id: string;
  userId: string;
  subject: string;
  description: string;
  category: string;
  priority: 'low' | 'medium' | 'high';
  status: 'open' | 'in_progress' | 'resolved' | 'closed';
  /** رد الدعم كما يقرؤه صاحب التذكرة في تطبيقه. */
  reply?: string;
  repliedAt?: string;
  createdAt: string;
}

/** حظر بين مستخدمَين — يخفي المحادثة ويمنع حجوزات جديدة بينهما (X2). */
export interface Block {
  blockerId: string;
  blockedId: string;
  createdAt: string;
}

/** بلاغ عن تقييم — للمراجعة الإدارية (X2). */
export interface ReviewReport {
  id: string;
  reviewId: string;
  reporterId: string;
  reason: string;
  createdAt: string;
}

export interface AppNotification {
  id: string;
  recipientId?: string;
  userId?: string;
  creatorId?: string;
  title: string;
  body: string;
  icon: string;
  read: boolean;
  createdAt: string;
}

/**
 * الحجز الضامن (escrow) الذي تفتحه الإدارة عند نزاع. حالة المال يجب أن
 * تبقى بعد إعادة التشغيل: لو ضاعت ظهر الأموال محرّرة وهي ليست كذلك.
 */
export interface EscrowHold {
  bookingId: string;
  amount: number;
  status: 'held' | 'released' | 'refunded';
  heldAt: string;
  releasedAt?: string;
}

// ─────────────────────────────────────────────────────────────
// Persistence
// ─────────────────────────────────────────────────────────────
// البيانات تُحفظ في ملف JSON داخل مجلد البيانات، فتبقى بعد إعادة
// التشغيل أو إعادة النشر. على منصات بلا قرص دائم (Vercel serverless)
// اضبط DATA_FILE على قرص دائم أو استبدل هذا الملف بقاعدة بيانات.
const dataFile =
  process.env.DATA_FILE ?? path.join(process.cwd(), 'data', 'db.json');

interface Snapshot {
  users: User[];
  workers: Worker[];
  bookings: Booking[];
  messages: ChatMessage[];
  walletTransactions: WalletTransaction[];
  loyalty: Record<string, LoyaltyRecord>;
  loyaltyCoupons: LoyaltyCoupon[];
  coupons: Coupon[];
  reviews: Review[];
  addresses: Address[];
  notifications: AppNotification[];
  tickets: SupportTicketRecord[];
  blocks: Block[];
  reviewReports: ReviewReport[];
  escrowHolds: EscrowHold[];
  holidays: Holiday[];
}

export let users: User[] = [];
export let workers: Worker[] = [];
export let bookings: Booking[] = [];
export let messages: ChatMessage[] = [];
export let walletTransactions: WalletTransaction[] = [];
export const loyaltyByUser = new Map<string, LoyaltyRecord>();
export let loyaltyCoupons: LoyaltyCoupon[] = [];
export let reviews: Review[] = [];
export let addresses: Address[] = [];
export let notifications: AppNotification[] = [];
export let tickets: SupportTicketRecord[] = [];
export let blocks: Block[] = [];
export let reviewReports: ReviewReport[] = [];
export let holidays: Holiday[] = [];
export const escrowHolds = new Map<string, EscrowHold>();

const COUPON_SEED: Coupon[] = [
  // 'خصم الترحيب' يُعرض في الشاشة الرئيسية؛ بدون firstBookingOnly يستطيع
  // نفس العميل أخذ 50% على كل حجز forever — تسريب مال لا عنوان العرض.
  {
    code: 'SERVI50',
    title: 'خصم الترحيب',
    discountPercent: 50,
    minTotal: 20,
    firstBookingOnly: true,
  },
  { code: 'SERVI15', title: 'وفّر 15%', discountPercent: 15, minTotal: 15 },
  {
    code: 'SHAHRI10',
    title: 'باقة الشهر',
    discountPercent: 10,
    minTotal: 120,
    firstBookingOnly: true,
  },
];

// كوبونات المنصة تُخزَّن مع بقية البيانات: ما تنشئه الإدارة من /admin/discounts
// يجب أن يصل فعلاً إلى /offers/apply وإلا بقيت الأكواد بلا أثر.
export let coupons: Coupon[] = [...COUPON_SEED];

export const MAX_BOOKING_AMOUNT = Number(
  process.env.MAX_BOOKING_AMOUNT ?? 2000,
);

function emptySnapshot(): Snapshot {
  return {
    users: [],
    workers: [],
    bookings: [],
    messages: [],
    walletTransactions: [],
    loyalty: {},
    loyaltyCoupons: [],
    coupons: [...COUPON_SEED],
    reviews: [],
    addresses: [],
    notifications: [],
    tickets: [],
    blocks: [],
    reviewReports: [],
    escrowHolds: [],
    holidays: [],
  };
}

function readSnapshot(): Snapshot {
  try {
    const raw = fs.readFileSync(dataFile, 'utf8');
    const parsed = JSON.parse(raw) as Partial<Snapshot>;
    return { ...emptySnapshot(), ...parsed };
  } catch {
    return emptySnapshot();
  }
}

function applySnapshot(snapshot: Snapshot): void {
  users = snapshot.users ?? [];
  workers = snapshot.workers ?? [];
  bookings = snapshot.bookings ?? [];
  messages = snapshot.messages ?? [];
  walletTransactions = snapshot.walletTransactions ?? [];
  reviews = snapshot.reviews ?? [];
  addresses = snapshot.addresses ?? [];
  notifications = snapshot.notifications ?? [];
  loyaltyCoupons = snapshot.loyaltyCoupons ?? [];
  coupons = snapshot.coupons ?? [...COUPON_SEED];
  tickets = snapshot.tickets ?? [];
  blocks = snapshot.blocks ?? [];
  reviewReports = snapshot.reviewReports ?? [];
  holidays = snapshot.holidays ?? [];
  loyaltyByUser.clear();
  for (const [userId, record] of Object.entries(snapshot.loyalty ?? {})) {
    loyaltyByUser.set(userId, record);
  }
  escrowHolds.clear();
  for (const hold of snapshot.escrowHolds ?? []) {
    escrowHolds.set(hold.bookingId, hold);
  }
}

/** استبدال الكاش من بوست كريت (يُستدعى عند الإقلاع قبل أي طلب). */
export function applyRemoteSnapshot(snapshot: Record<string, unknown> | null): void {
  if (snapshot) applySnapshot({ ...emptySnapshot(), ...snapshot } as Snapshot);
}

/** بناء اللقطة الحالية — تُمرَّر إلى طبقة بوست كريت. */
function currentSnapshot(): Snapshot {
  return {
    users,
    workers,
    bookings,
    messages,
    walletTransactions,
    loyalty: Object.fromEntries(loyaltyByUser),
    loyaltyCoupons,
    coupons,
    reviews,
    addresses,
    notifications,
    tickets,
    blocks,
    reviewReports,
    escrowHolds: [...escrowHolds.values()],
    holidays,
  };
}

/** يحفظ كل البيانات (بوست كريت في الإنتاج، ملف JSON في التطوير). */
export function persist(): void {
  queuePersist(currentSnapshot);
}

/** يشغّل بيانات أولية للتطوير المحلي فقط — لا في الإنتاج. */
function seedDevelopmentData(): void {
  if (process.env.NODE_ENV === 'production') return;
  if (users.length > 0) return;

  const devPassword = process.env.DEV_SEED_PASSWORD;
  if (!devPassword) {
    // eslint-disable-next-line no-console
    console.warn(
      'No DEV_SEED_PASSWORD set — skipping demo accounts. Register through the API instead.',
    );
    return;
  }

  const now = new Date().toISOString();
  const seed: Array<[string, string, AppRole]> = [
    ['customer@example.com', 'عميل تجريبي', 'customer'],
    ['worker@example.com', 'عاملة تجريبية', 'worker'],
    ['company@example.com', 'شركة تنظيف', 'company'],
  ];
  for (const [email, name, role] of seed) {
    users.push({
      id: `u_${role}_${Math.random().toString(36).slice(2, 8)}`,
      name,
      email,
      role,
      passwordHash: bcrypt.hashSync(devPassword, 10),
      createdAt: now,
      sessions: [],
    });
  }
  if (!users.some((u) => u.role === 'admin')) {
    users.push({
      id: 'u_admin_dev',
      name: 'إدارة المنصة',
      email: 'admin@example.com',
      role: 'admin',
      passwordHash: bcrypt.hashSync(devPassword, 10),
      createdAt: now,
      sessions: [],
    });
  }
}

function seedWorkers(): void {
  if (workers.length > 0) return;
  // كتالوج العاملات يُدار من لوحة الإدارة؛ لا تقييمات ولا صور مُختلقة.
  // الأسعار بالدولار وتخضع لمنطق العملة في التطبيق وحده؛ الأرقام أدناه
  // تعادل ما يدفعه عراقي فعلياً بالساعة (10،500–13،200 د.ع).
  workers = [
    {
      id: 'w_cleaning_1',
      name: 'فريق التنظيف المنزلي',
      city: 'بغداد - الكرادة',
      category: 'تنظيف منزلي',
      experienceYears: 0,
      hourlyRate: 8,
      bio: 'تنظيف شامل للمنزل: غرف، مطبخ، حمّامات.',
      available: true,
    },
    {
      id: 'w_care_1',
      name: 'فريق رعاية الأطفال',
      city: 'بغداد - المنصور',
      category: 'رعاية أطفال',
      experienceYears: 0,
      hourlyRate: 10,
      bio: 'رعاية الأطفال داخل المنزل حسب ساعات متفق عليها.',
      available: true,
    },
    {
      id: 'w_cooking_1',
      name: 'فريق الطبخ المنزلي',
      city: 'البصرة',
      category: 'طبخ منزلي',
      experienceYears: 0,
      hourlyRate: 9,
      bio: 'إعداد وجبات منزلية يومية أو أسبوعية.',
      available: true,
    },
  ];
}

function bootstrap(): void {
  applySnapshot(readSnapshot());
  seedDevelopmentData();
  seedWorkers();
  // المدير في الإنتاج يُنشأ من متغيرات البيئة فقط.
  const adminEmail = process.env.ADMIN_EMAIL;
  const adminPassword = process.env.ADMIN_PASSWORD;
  if (
    process.env.NODE_ENV === 'production' &&
    adminEmail &&
    adminPassword &&
    !users.some((u) => u.role === 'admin')
  ) {
    users.push({
      id: `u_admin_${Date.now()}`,
      name: process.env.ADMIN_NAME ?? 'إدارة المنصة',
      email: adminEmail,
      role: 'admin',
      passwordHash: bcrypt.hashSync(adminPassword, 10),
      createdAt: new Date().toISOString(),
      sessions: [],
    });
    persist();
  }
}

bootstrap();

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────

export function getWalletBalance(userId: string): number {
  return walletTransactions
    .filter((t) => t.userId === userId)
    .reduce((sum, t) => sum + t.amount, 0);
}

export function loyaltyFor(userId: string): LoyaltyRecord {
  return loyaltyByUser.get(userId) ?? { points: 0, history: [] };
}

/** متوسط تقييم العاملة من التقييمات الحقيقية فقط. */
export function workerRating(workerId: string): {
  rating: number;
  count: number;
} {
  const list = reviews.filter((r) => r.workerId === workerId);
  if (list.length === 0) return { rating: 0, count: 0 };
  const sum = list.reduce((acc, r) => acc + r.rating, 0);
  return { rating: Number((sum / list.length).toFixed(1)), count: list.length };
}

export async function createUser(input: {
  name: string;
  email: string;
  password: string;
  role: AppRole;
  location?: string;
  phone?: string;
  referralCode?: string;
}): Promise<User> {
  const user: User = {
    id: `u_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
    name: input.name,
    email: input.email,
    role: input.role,
    passwordHash: await bcrypt.hash(input.password, 10),
    createdAt: new Date().toISOString(),
    sessions: [],
  };
  if (input.location) user.location = input.location;
  if (input.phone) user.phone = input.phone;
  users.push(user);
  if (input.referralCode) {
    const referredBy = findUserByEmail(input.referralCode);
    if (referredBy && referredBy.id !== user.id) {
      void applyReferral(referredBy.id, user.id);
    }
  }
  persist();
  return user;
}

export async function updateUserPassword(
  user: User,
  newPassword: string,
): Promise<void> {
  user.passwordHash = await bcrypt.hash(newPassword, 10);
  persist();
}

/** يحذف المستخدم وكل بياناته المرتبطة (متطلب Apple 5.1.1(v)). */
export function deleteUserData(userId: string): void {
  const ownedBookingIds = new Set(
    bookings.filter((b) => b.userId === userId).map((b) => b.id),
  );
  users = users.filter((u) => u.id !== userId);
  bookings = bookings.filter((b) => b.userId !== userId);
  messages = messages.filter((m) => m.senderId !== userId);
  walletTransactions = walletTransactions.filter((t) => t.userId !== userId);
  loyaltyByUser.delete(userId);
  loyaltyCoupons = loyaltyCoupons.filter((c) => c.userId !== userId);
  reviews = reviews.filter((r) => r.userId !== userId);
  addresses = addresses.filter((a) => a.userId !== userId);
  notifications = notifications.filter((n) => n.userId !== userId);
  workers = workers.filter((w) => w.userId !== userId);
  blocks = blocks.filter((b) => b.blockerId !== userId && b.blockedId !== userId);
  // الحجز الضامن على حجز لم يعد موجوداً يبقى مالاً معلقاً بلا صاحب.
  for (const id of ownedBookingIds) escrowHolds.delete(id);
  persist();
}

export function findUserById(id: string): User | undefined {
  return users.find((u) => u.id === id);
}

/** إلغاء جلسة مستخدم (يُستدعى عند الخروج أو عند محاولة إعادة الاستخدام). */
export function revokeSessions(userId: string): void {
  const user = findUserById(userId);
  if (!user) return;
  user.sessions = [];
  persist();
}

/** جلسة جديدة (تُستدعى عند تسجيل الدخول / التسجيل). */
export function addSession(userId: string, deviceName: string): string {
  const user = findUserById(userId);
  if (!user) return '';
  const id = makeId('sess');
  user.sessions.push({ id, deviceName, createdAt: new Date().toISOString() });
  persist();
  return id;
}

/** الجلسات النشطة للمستخدم (لقائمة جهازه). */
export function getSessions(userId: string) {
  return (findUserById(userId)?.sessions ?? [])
    .slice()
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
}

export function deleteSession(userId: string, sessionId: string): void {
  const user = findUserById(userId);
  if (!user) return;
  user.sessions = user.sessions.filter((s) => s.id !== sessionId);
  persist();
}

/** فحص كود الإحالة عند التسجيل — يمنح نقاط للعزيف والمُحزّم. */
export async function applyReferral(
  referrerId: string,
  newUserId: string,
): Promise<{ ok: boolean; points: number; pointsToFriend: number }> {
  const referrer = findUserById(referrerId);
  const newUser = findUserById(newUserId);
  if (!referrer || !newUser) {
    return { ok: false, points: 0, pointsToFriend: 0 };
  }
  const record = loyaltyByUser.get(referrerId) ?? { points: 0, history: [] };
  if (!record.history.some((h) => h.title === 'إحالة صديق')) {
    record.points += 100;
    record.history.unshift({
      title: 'إحالة صديق',
      points: 100,
      at: new Date().toISOString(),
    });
    const newRecord =
      loyaltyByUser.get(newUserId) ?? { points: 0, history: [] };
    newRecord.points += 100;
    newRecord.history.unshift({
      title: 'مكافأة إحالة',
      points: 100,
      at: new Date().toISOString(),
    });
    loyaltyByUser.set(newUserId, newRecord);
    loyaltyByUser.set(referrerId, record);
    persist();
    return {
      ok: true,
      points: newRecord.points,
      pointsToFriend: record.points,
    };
  }
  return {
    ok: true,
    points: loyaltyByUser.get(newUserId)?.points ?? 0,
    pointsToFriend: record.points,
  };
}

export function findUserByEmail(email: string): User | undefined {
  return users.find((u) => u.email.toLowerCase() === email.toLowerCase());
}

export function makeId(prefix: string): string {
  return `${prefix}_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`;
}
