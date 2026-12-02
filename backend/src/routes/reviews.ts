import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthedRequest } from '../middleware/auth';
import {
  bookings,
  loyaltyByUser,
  makeId,
  persist,
  reviewReports,
  reviews,
  workerRating,
} from '../store';
import { filterText } from '../services/moderation';

const router = Router();

router.get('/worker/:workerId', (req, res) => {
  const list = reviews
    .filter((r) => r.workerId === req.params.workerId)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  const { rating, count } = workerRating(req.params.workerId);
  res.json({
    reviews: list.map((r) => ({
      id: r.id,
      rating: r.rating,
      comment: r.comment,
      createdAt: r.createdAt,
    })),
    average: rating,
    count,
  });
});

const reviewSchema = z.object({
  bookingId: z.string().min(1),
  rating: z.number().int().min(1).max(5),
  comment: z.string().max(1000).optional(),
});

router.post('/', requireAuth, (req: AuthedRequest, res) => {
  const parsed = reviewSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات التقييم غير صحيحة' });
    return;
  }

  const booking = bookings.find(
    (b) => b.id === parsed.data.bookingId && b.userId === req.user!.id,
  );
  if (!booking) {
    res.status(404).json({ message: 'الحجز غير موجود' });
    return;
  }
  if (booking.status !== 'completed') {
    res.status(400).json({ message: 'يمكنك تقييم الحجوزات المكتملة فقط' });
    return;
  }
  if (reviews.some((r) => r.bookingId === booking.id)) {
    res.status(409).json({ message: 'قيّمت هذا الحجز سابقاً' });
    return;
  }

  const review = {
    id: makeId('r'),
    workerId: booking.workerId,
    userId: req.user!.id,
    bookingId: booking.id,
    rating: parsed.data.rating,
    // فلتر الكلمات يُطبَّق على نص التقييم قبل الحفظ (X2).
    comment: filterText(parsed.data.comment?.trim() ?? ''),
    createdAt: new Date().toISOString(),
  };
  reviews.push(review);

  // نقاط على أي تقييم صادق — لا مكافأة على خمس نجوم فقط (Apple 5.6).
  const record = loyaltyByUser.get(req.user!.id) ?? { points: 0, history: [] };
  record.points += 10;
  record.history.unshift({
    title: 'تقييم الخدمة',
    points: 10,
    at: new Date().toISOString(),
  });
  loyaltyByUser.set(req.user!.id, record);

  persist();
  res.status(201).json(review);
});

/** بلاغ عن تقييم — يُراجع إدارياً خلال 24 ساعة (Apple 1.2). */
const reportSchema = z.object({ reason: z.string().min(3).max(500) });

router.post('/:id/report', requireAuth, (req: AuthedRequest, res) => {
  const review = reviews.find((r) => r.id === String(req.params.id));
  if (!review) {
    res.status(404).json({ message: 'التقييم غير موجود' });
    return;
  }
  const parsed = reportSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات التقييم غير صحيحة' });
    return;
  }
  reviewReports.push({
    id: makeId('rr'),
    reviewId: review.id,
    reporterId: req.user!.id,
    reason: parsed.data.reason.trim(),
    createdAt: new Date().toISOString(),
  });
  persist();
  res.status(201).json({ ok: true, message: 'استُلم البلاغ' });
});

export default router;
