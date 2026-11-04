import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthedRequest } from '../middleware/auth';
import { makeId, persist, tickets } from '../store';

const router = Router();

/**
 * تذاكر الدعم تُحفظ على الخادم — لا "تم الإرسال" كاذبة (X4).
 * الإدارة تراها عبر /admin، والعميل يرى تذاكره هنا.
 */

const ticketSchema = z.object({
  subject: z.string().min(3).max(120),
  description: z.string().min(5).max(2000),
  category: z.enum(['حجز', 'دفع', 'عملية', 'شكوى', 'اقتراح', 'أخرى']),
  priority: z.enum(['low', 'medium', 'high']).optional(),
});

router.post('/tickets', requireAuth, (req: AuthedRequest, res) => {
  const parsed = ticketSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'Invalid payload' });
    return;
  }
  const ticket = {
    id: makeId('t'),
    userId: req.user!.id,
    subject: parsed.data.subject.trim(),
    description: parsed.data.description.trim(),
    category: parsed.data.category,
    priority: parsed.data.priority ?? 'medium',
    status: 'open' as const,
    createdAt: new Date().toISOString(),
  };
  tickets.unshift(ticket);
  persist();
  res.status(201).json(ticket);
});

router.get('/tickets', requireAuth, (req: AuthedRequest, res) => {
  const mine = tickets
    .filter((t) => t.userId === req.user!.id)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  res.json({ tickets: mine });
});

export default router;
