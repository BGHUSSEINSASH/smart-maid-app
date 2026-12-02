import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';
import {
  MAX_BOOKING_AMOUNT,
  bookings,
  loyaltyByUser,
  makeId,
  notifications,
  persist,
  workers,
  type Booking,
} from '../store';
import { computePrice } from '../services/pricing';
import { checkCoupon, consumeCoupon } from '../services/coupons';
import { isBlocked } from '../services/moderation';

const router = Router();

/** إلغاء مجاني حتى 24 ساعة قبل الموعد. */
export const FREE_CANCEL_HOURS = 24;

/** عربية الحالة كما تصل في الإشعار — لا مفاتيح خادم خام في نص المستخدم. */
export function bookingStatusLabelAr(status: string): string {
  switch (status) {
    case 'pending':
      return 'بانتظار القبول';
    case 'accepted':
      return 'مقبول';
    case 'in_progress':
      return 'جارٍ التنفيذ';
    case 'rejected':
      return 'مرفوض';
    case 'completed':
      return 'مكتمل';
    case 'cancelled':
      return 'ملغى';
    default:
      return status;
  }
}

const bookingSchema = z.object({
  workerId: z.string().min(1),
  contractType: z.enum(['hourly', 'daily', 'weekly', 'monthly']),
  hours: z.number().int().positive().max(24),
  scheduledFor: z.string().min(10),
  addressId: z.string().optional(),
  notes: z.string().max(500).optional(),
  paymentMethod: z.enum(['cash', 'card']).default('cash'),
  couponCode: z.string().min(2).max(40).optional(),
});

/**
 * كود إنهاء من أربعة أرقام يُصدره الخادم عند إنشاء الحجز. العاملة تلزم
 * بإدخاله قبل تعليم الحجز كمكتمل، وإلا استطاعت تحصيل مقابل خدمة لم تتم —
 * وهو ما يحوّل النقاط والمال إلى رقم على الورق فقط.
 */
export function makeCompletionCode(): string {
  return String(Math.floor(1000 + Math.random() * 9000));
}

/** الحجوزات القديمة لم تولّد كوداً: يُولَّد عند القراءة ويُحفظ. */
export function ensureCompletionCode(booking: Booking): string {
  if (!booking.completionCode) {
    booking.completionCode = makeCompletionCode();
    persist();
  }
  return booking.completionCode;
}

/** نسخة الحجز كما تراها العاملة — الكود للعميل وحده. */
function forWorker(booking: Booking): Booking {
  return { ...booking, completionCode: undefined };
}

router.post('/', requireAuth, requireRole('customer'), (req: AuthedRequest, res) => {
  const parsed = bookingSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات الحجز غير مكتملة' });
    return;
  }

  const worker = workers.find((item) => item.id === parsed.data.workerId);
  if (!worker || !worker.available) {
    res.status(404).json({ message: 'العاملة غير متاحة للحجز الآن' });
    return;
  }
  if (worker.userId === req.user!.id) {
    res.status(400).json({ message: 'لا يمكنك حجز خدمتك لنفسك' });
    return;
  }
  // حظر متبادل: لا حجز جديد بين طرفين متحاربين (X2).
  if (worker.userId && isBlocked(req.user!.id, worker.userId)) {
    res.status(403).json({ message: 'لا يمكنك الحجز من هذه العاملة' });
    return;
  }

  const scheduled = new Date(parsed.data.scheduledFor);
  if (Number.isNaN(scheduled.getTime()) || scheduled.getTime() < Date.now()) {
    res.status(400).json({ message: 'اختر موعداً في المستقبل' });
    return;
  }

  let total = computePrice(
    worker.hourlyRate,
    parsed.data.contractType,
    parsed.data.hours,
  );
  if (total <= 0) {
    res.status(400).json({ message: 'قيمة الحجز غير صالحة' });
    return;
  }
  // سقف المبلغ يُفرض على الخادم، لا في التطبيق فقط.
  if (total > MAX_BOOKING_AMOUNT) {
    res.status(400).json({
      message: `الحد الأقصى لقيمة الحجز ${MAX_BOOKING_AMOUNT} دولارًا`,
      max: MAX_BOOKING_AMOUNT,
    });
    return;
  }

  // الكوبون يُقيَّم ويُستهلك على الخادم، حتى لا يختلف ما يراه العميل عن
  // المبلغ المحفوظ في الحجز وما يُبنى عليه تحويل العاملة.
  let couponCode: string | undefined;
  let discountPercent: number | undefined;
  if (parsed.data.couponCode) {
    const check = checkCoupon(parsed.data.couponCode, req.user!.id, total);
    if (!check.ok) {
      res.status(400).json({
        message: check.message,
        ...(check.minTotal === undefined ? {} : { minTotal: check.minTotal }),
      });
      return;
    }
    const net = total - check.discount;
    if (net <= 0) {
      res.status(400).json({ message: 'خصم هذا العرض يساوي قيمة الحجز كاملة' });
      return;
    }
    couponCode = check.coupon.code;
    discountPercent = check.coupon.discountPercent;
    total = Math.round(net * 100) / 100;
  }

  const booking: Booking = {
    id: makeId('b'),
    userId: req.user!.id,
    workerId: worker.id,
    contractType: parsed.data.contractType,
    hours: parsed.data.hours,
    scheduledFor: scheduled.toISOString(),
    addressId: parsed.data.addressId,
    notes: parsed.data.notes,
    total,
    couponCode,
    discountPercent,
    paymentMethod: parsed.data.paymentMethod,
    status: 'pending',
    paymentStatus: 'unpaid',
    completionCode: makeCompletionCode(),
    createdAt: new Date().toISOString(),
  };

  bookings.unshift(booking);
  if (couponCode) consumeCoupon(couponCode, req.user!.id);

  // إشعار للعاملة صاحبة الملف.
  if (worker.userId) {
    notifications.unshift({
      id: makeId('n'),
      userId: worker.userId,
      title: 'طلب حجز جديد',
      body: `لديك طلب حجز جديد بقيمة ${total} دولارًا`,
      icon: 'booking',
      read: false,
      createdAt: new Date().toISOString(),
    });
  }
  persist();
  res.status(201).json(booking);
});

router.get('/', requireAuth, (req: AuthedRequest, res) => {
  const list = bookings
    .filter((b) => b.userId === req.user!.id)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  // صاحب الحجز يرى كود الإنهاء؛ يُولَّد للحجز القديم عند أول قراءة.
  list.forEach((b) => ensureCompletionCode(b));
  res.json({ bookings: list, count: list.length });
});

/** التاريخ الأرشيفي للعاملة — قائمة وظائفها الفواتير (لا للعميل). */
router.get('/worker/history', requireAuth, requireRole('worker'), (req: AuthedRequest, res) => {
  const profile = workers.find((w) => w.userId === req.user!.id);
  const list = bookings
    .filter((b) => b.workerId === profile?.id)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  res.json({ bookings: list, count: list.length });
});

/** إلغاء الوظيفة بالعاملة نفسها — بديل حي وصادق. */
router.patch('/:id/cancel-worker', requireAuth, (req: AuthedRequest, res) => {
  const booking = bookings.find((b) => b.id === String(req.params.id));
  if (!booking) {
    res.status(404).json({ message: 'الحجز غير موجود' });
    return;
  }
  if (booking.userId !== req.user!.id && req.user!.role !== 'admin') {
    res.status(403).json({ message: 'Forbidden' });
    return;
  }
  if (booking.status !== 'pending' && booking.status !== 'accepted') {
    res.status(409).json({
      message:
        booking.status === 'cancelled'
          ? 'الحجز ملغى بالفعل'
          : 'لا يمكن الإلغاء بعد بدء الحجز',
    });
    return;
  }
  booking.status = 'cancelled';
  if (booking.paymentStatus === 'paid' && booking.paymentMethod === 'card') {
    booking.paymentStatus = 'refunded';
  }
  persist();
  res.json(booking);
});

/** طلبات العاملات الواردة عبر ملف العاملة الخاص بالحساب. */
router.get(
  '/worker/incoming',
  requireAuth,
  requireRole('worker'),
  (req: AuthedRequest, res) => {
    const profile = workers.find((w) => w.userId === req.user!.id);
    if (!profile) {
      res.json({ bookings: [], count: 0 });
      return;
    }
    const list = bookings
      .filter((b) => b.workerId === profile.id)
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
      // العاملة لا ترى الكود: رؤيته تلغي شرط الحضور.
      .map(forWorker);
    res.json({ bookings: list, count: list.length });
  },
);

router.get('/:id', requireAuth, (req: AuthedRequest, res) => {
  const booking = ownedBooking(req, String(req.params.id));
  if (!booking) {
    res.status(404).json({ message: 'الحجز غير موجود' });
    return;
  }
  if (booking.userId === req.user!.id) {
    ensureCompletionCode(booking);
    res.json(booking);
    return;
  }
  res.json(forWorker(booking));
});

const statusSchema = z.object({
  status: z.enum(['accepted', 'rejected', 'in_progress', 'completed']),
  completionCode: z.string().trim().min(4).max(6).optional(),
});

/**
 * الانتقالات المسموحة من الحالة الحالية. بلا هذا القيد يستطيع عميل خام
 * نقل حجز مرفوض إلى مكتمل وتحصيله.
 */
const ALLOWED_TRANSITIONS: Record<Booking['status'], Booking['status'][]> = {
  pending: ['accepted', 'rejected'],
  accepted: ['in_progress', 'completed', 'rejected'],
  in_progress: ['completed'],
  rejected: [],
  completed: [],
  cancelled: [],
};

/** تغيير حالة الحجز — للعاملة صاحبة الطلب أو للمدير فقط. */
router.patch(
  '/:id/status',
  requireAuth,
  requireRole('worker', 'admin'),
  (req: AuthedRequest, res) => {
    const parsed = statusSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ message: 'حالة الحجز غير صالحة' });
      return;
    }
    const booking = bookings.find((b) => b.id === String(req.params.id));
    if (!booking) {
      res.status(404).json({ message: 'الحجز غير موجود' });
      return;
    }
    if (req.user!.role !== 'admin') {
      const profile = workers.find((w) => w.userId === req.user!.id);
      if (!profile || profile.id !== booking.workerId) {
        res.status(403).json({ message: 'لا تملك صلاحية لهذا الإجراء' });
        return;
      }
    }
    if (booking.status === 'cancelled') {
      res.status(400).json({ message: 'هذا الحجز مُلغى' });
      return;
    }
    // المدير يستثنى من الانتقالات: تسويات الدعم تمرّ بحالات استثنائية.
    if (
      req.user!.role !== 'admin' &&
      !ALLOWED_TRANSITIONS[booking.status].includes(parsed.data.status)
    ) {
      res.status(409).json({
        message: `لا يمكن نقل الحجز من «${bookingStatusLabelAr(booking.status)}» إلى «${bookingStatusLabelAr(parsed.data.status)}»`,
      });
      return;
    }
    // الإنهاء يحتاج كود العميل: بدونه تستطيع العاملة تعليم خدمة غير منجزة
    // كمكتملة وتحصيل مقابلها وإضافة النقاط لرصيدها. المدير يستثنى من الشرط
    // لأن التسويات الاستثنائية يمرّ بها عبر الدعم.
    if (parsed.data.status === 'completed' && req.user!.role !== 'admin') {
      const expected = ensureCompletionCode(booking);
      if (!parsed.data.completionCode) {
        res.status(400).json({
          message: 'أدخل كود الإنهاء الذي عند العميل',
          code: 'completion_code_required',
        });
        return;
      }
      if (parsed.data.completionCode !== expected) {
        res.status(400).json({
          message: 'كود الإنهاء غير صحيح — اطلب من العميل قراءة الكود من حجزه',
        });
        return;
      }
    }
    booking.status = parsed.data.status;
    if (parsed.data.status === 'completed' && booking.paymentMethod === 'cash') {
      booking.paymentStatus = 'paid';
      // النقاط تُمنح على الخادم فقط بعد إتمام الخدمة.
      const record = loyaltyByUser.get(booking.userId) ?? {
        points: 0,
        history: [],
      };
      const earned = Math.round(booking.total);
      record.points += earned;
      record.history.unshift({
        title: 'إتمام حجز',
        points: earned,
        at: new Date().toISOString(),
      });
      loyaltyByUser.set(booking.userId, record);
    }
    notifications.unshift({
      id: makeId('n'),
      userId: booking.userId,
      title: 'تحديث حالة الحجز',
      body: `حجزك أصبح: ${bookingStatusLabelAr(parsed.data.status)}`,
      icon: 'booking',
      read: false,
      createdAt: new Date().toISOString(),
    });
    persist();
    res.json(booking);
  },
);

/** إلغاء الحجز — الزبون صاحب الحجز أو المدير. */
router.patch('/:id/cancel', requireAuth, (req: AuthedRequest, res) => {
  const booking = bookings.find((b) => b.id === String(req.params.id));
  if (!booking) {
    res.status(404).json({ message: 'الحجز غير موجود' });
    return;
  }
  if (booking.userId !== req.user!.id && req.user!.role !== 'admin') {
    res.status(403).json({ message: 'لا تملك صلاحية لهذا الإجراء' });
    return;
  }
  if (booking.status === 'completed') {
    res.status(400).json({ message: 'لا يمكن إلغاء حجز مكتمل' });
    return;
  }
  if (booking.status === 'cancelled') {
    res.json(booking);
    return;
  }

  const hoursUntil = (new Date(booking.scheduledFor).getTime() - Date.now()) / 36e5;
  if (hoursUntil < FREE_CANCEL_HOURS && booking.paymentStatus === 'paid') {
    // بعد نافذة الإلغاء المجاني: تُحوَّل للمراجعة لاسترجاع جزئي.
    res.status(409).json({
      message: `الإلغاء قبل أقل من ${FREE_CANCEL_HOURS} ساعات من الموعد يحتاج مراجعة الدعم لاسترداد جزئي`,
      code: 'late_cancellation',
    });
    return;
  }

  booking.status = 'cancelled';
  let refunded = false;
  if (booking.paymentStatus === 'paid' && booking.paymentMethod === 'card') {
    booking.paymentStatus = 'refunded';
    refunded = true;
  }
  notifications.unshift({
    id: makeId('n'),
    userId: booking.userId,
    title: 'تم إلغاء الحجز',
    body: refunded
      ? 'أُلغي حجزك، والمبلغ المدفوع مُسجَّل للاسترداد.'
      : 'أُلغي حجزك. لا مبلغ مستحق عليك.',
    icon: 'booking',
    read: false,
    createdAt: new Date().toISOString(),
  });
  persist();
  res.json(booking);
});

const rescheduleSchema = z.object({
  scheduledFor: z.string().min(10),
});

/**
 * إعادة جدولة الحجز — الزبون صاحب الحجز أو المدير.
 *
 * المهلة نفسها التي تحكم الإلغاء المجاني: تغيير موعد قريب من الخدمة يفسد جدول
 * العاملة كما يفسده الإلغاء، فيُرفض ويُحال للدعم بدل أن يُحفظ بلا مساءلة.
 */
router.patch('/:id/reschedule', requireAuth, (req: AuthedRequest, res) => {
  const parsed = rescheduleSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'اختر موعداً جديداً' });
    return;
  }
  const booking = bookings.find((b) => b.id === String(req.params.id));
  if (!booking) {
    res.status(404).json({ message: 'الحجز غير موجود' });
    return;
  }
  if (booking.userId !== req.user!.id && req.user!.role !== 'admin') {
    res.status(403).json({ message: 'لا تملك صلاحية لهذا الإجراء' });
    return;
  }
  if (booking.status === 'completed') {
    res.status(400).json({ message: 'لا يمكن إعادة جدولة حجز مكتمل' });
    return;
  }
  if (booking.status === 'cancelled' || booking.status === 'rejected') {
    res.status(400).json({ message: 'هذا الحجز مُلغى: احجز موعداً جديداً' });
    return;
  }
  if (booking.status === 'in_progress') {
    res
      .status(409)
      .json({ message: 'العاملة بدأت الخدمة: لا يمكن تغيير الموعد الآن' });
    return;
  }

  const scheduled = new Date(parsed.data.scheduledFor);
  if (Number.isNaN(scheduled.getTime())) {
    res.status(400).json({ message: 'تاريخ غير صالح' });
    return;
  }
  if (scheduled.getTime() < Date.now()) {
    res.status(400).json({ message: 'اختر موعداً في المستقبل' });
    return;
  }

  const hoursUntil = (new Date(booking.scheduledFor).getTime() - Date.now()) / 36e5;
  if (req.user!.role !== 'admin' && hoursUntil < FREE_CANCEL_HOURS) {
    res.status(409).json({
      message: `إعادة الجدولة متاحة حتى ${FREE_CANCEL_HOURS} ساعة قبل الموعد. للموعد الأقرب راسل الدعم أو العاملة.`,
      code: 'late_reschedule',
    });
    return;
  }

  booking.scheduledFor = scheduled.toISOString();
  booking.rescheduledAt = new Date().toISOString();
  // العاملة قبلت موعداً بعينه، فالموعد الجديد يحتاج قبولها من جديد.
  const needsAcceptance = booking.status === 'accepted';
  if (needsAcceptance) booking.status = 'pending';

  const worker = workers.find((w) => w.id === booking.workerId);
  if (worker?.userId) {
    notifications.unshift({
      id: makeId('n'),
      userId: worker.userId,
      title: 'طلب إعادة جدولة',
      body: needsAcceptance
        ? 'غيّر العميل موعد حجزه وينتظر تأكيدك للموعد الجديد'
        : 'غيّر العميل موعد حجزه — راجعي الطلب في قائمتك',
      icon: 'booking',
      read: false,
      createdAt: new Date().toISOString(),
    });
  }
  notifications.unshift({
    id: makeId('n'),
    userId: booking.userId,
    title: 'تم تغيير موعد الحجز',
    body: needsAcceptance
      ? 'حُفظ موعدك الجديد وبانتظار تأكيد العاملة'
      : 'حُفظ موعدك الجديد للحجز',
    icon: 'booking',
    read: false,
    createdAt: new Date().toISOString(),
  });
  persist();
  res.json(booking);
});

function ownedBooking(req: AuthedRequest, id: string): Booking | undefined {  const booking = bookings.find((b) => b.id === id);
  if (!booking) return undefined;
  if (booking.userId === req.user!.id) return booking;
  if (req.user!.role === 'admin') return booking;
  const profile = workers.find((w) => w.userId === req.user!.id);
  if (profile && profile.id === booking.workerId) return booking;
  return undefined;
}

export default router;
