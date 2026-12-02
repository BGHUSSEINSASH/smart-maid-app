import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';
import { bookings, escrowHolds, persist } from '../store';

import { logAudit } from './audit';

const router = Router();

const holdSchema = z.object({
  bookingId: z.string().min(1),
});

/** الحجز الضامن يُدار من الخادم فقط: المبلغ يأتي من الحجز لا من العميل. */
router.post(
  '/hold',
  requireAuth,
  requireRole('admin'),
  (req: AuthedRequest, res) => {
    const parsed = holdSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'بيانات غير صحيحة' });
      return;
    }
    const booking = bookings.find((b) => b.id === parsed.data.bookingId);
    if (!booking) {
      res.status(404).json({ error: 'حجز غير موجود' });
      return;
    }
    if (escrowHolds.has(booking.id)) {
      res.status(409).json({ error: 'الحجز محجوز بالفعل' });
      return;
    }
    escrowHolds.set(booking.id, {
      bookingId: booking.id,
      amount: booking.total,
      status: 'held',
      heldAt: new Date().toISOString(),
    });
    persist();
    logAudit(
      'lock',
      `حجز ${booking.total} دولارًا للحجز ${booking.id}`,
      req.user?.id,
    );
    res.json({
      ok: true,
      message: `حُجز مبلغ ${booking.total} دولارًا من الحجز ${booking.id}`,
    });
  },
);

router.post(
  '/release',
  requireAuth,
  requireRole('admin'),
  (req: AuthedRequest, res) => {
    const parsed = holdSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'بيانات غير صحيحة' });
      return;
    }
    const hold = escrowHolds.get(parsed.data.bookingId);
    if (!hold) {
      res.status(404).json({ error: 'لا يوجد حجز محجوز' });
      return;
    }
    if (hold.status !== 'held') {
      res.status(400).json({ error: 'الحجز غير محجوز حالياً' });
      return;
    }
    hold.status = 'released';
    hold.releasedAt = new Date().toISOString();
    persist();
    logAudit(
      'money',
      `تحرير ${hold.amount} من الحجز الضامن ${hold.bookingId}`,
      req.user?.id,
    );
    res.json({
      ok: true,
      message: `حُرر مبلغ ${hold.amount} دولارًا للعاملة من الحجز ${hold.bookingId}`,
    });
  },
);

/**
 * تسوية النزاع لصالح العميل: المبلغ يرجع له لا للعاملة. بلا هذا المسار
 * يكون الحجز الضامن حماية للعاملة وحدها وتبقى حالة 'refunded' بلا صاحب.
 */
router.post(
  '/refund',
  requireAuth,
  requireRole('admin'),
  (req: AuthedRequest, res) => {
    const parsed = holdSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'بيانات غير صحيحة' });
      return;
    }
    const hold = escrowHolds.get(parsed.data.bookingId);
    if (!hold) {
      res.status(404).json({ error: 'لا يوجد حجز محجوز' });
      return;
    }
    if (hold.status !== 'held') {
      res.status(400).json({ error: 'الحجز غير محجوز حالياً' });
      return;
    }
    const booking = bookings.find((b) => b.id === hold.bookingId);
    hold.status = 'refunded';
    hold.releasedAt = new Date().toISOString();
    if (booking) booking.paymentStatus = 'refunded';
    persist();
    logAudit(
      'money',
      `إرجاع ${hold.amount} للعميل من الحجز الضامن ${hold.bookingId}`,
      req.user?.id,
    );
    res.json({
      ok: true,
      message: `أُعيد مبلغ ${hold.amount} دولارًا إلى العميل من الحجز ${hold.bookingId}`,
    });
  },
);

router.get('/booking/:id', requireAuth, (req: AuthedRequest, res) => {
  const booking = bookings.find((b) => b.id === String(req.params.id));
  if (!booking) {
    res.status(404).json({ error: 'حجز غير موجود' });
    return;
  }
  const isOwner = booking.userId === req.user!.id;
  if (!isOwner && req.user!.role !== 'admin') {
    res.status(403).json({ error: 'ليست لديك صلاحية لهذا الحجز' });
    return;
  }
  const hold = escrowHolds.get(String(req.params.id));
  if (!hold) {
    res.json({ status: 'none' });
    return;
  }
  res.json({
    status: hold.status,
    amount: hold.amount,
    heldAt: hold.heldAt,
    ...(hold.releasedAt ? { releasedAt: hold.releasedAt } : {}),
  });
});

export default router;
