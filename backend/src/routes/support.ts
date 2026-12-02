import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';
import {
  makeId,
  notifications,
  persist,
  tickets,
  users,
  type SupportTicketRecord,
} from '../store';
import { logAudit } from './audit';

const router = Router();

/**
 * تذاكر الدعم تُحفظ على الخادم — لا "تم الإرسال" كاذبة (X4).
 * الإدارة تراها وتُجيبها هنا، والعميل يرى تذاكره مع الرد.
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
    res.status(400).json({ message: 'بيانات الرسالة غير مكتملة' });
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
  const isAdmin = req.user!.role === 'admin';
  // صاحب التذكرة وحده يرى نصّها؛ الإدارة ترى الكلّ بأسماء أصحابه لأن
  // بلا ذلك لا تعرف من تُجيبه.
  const list = (
    isAdmin ? tickets : tickets.filter((t) => t.userId === req.user!.id)
  )
    .slice()
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
    .map((t) => {
      if (!isAdmin) return t;
      const owner = users.find((u) => u.id === t.userId);
      return {
        ...t,
        ownerName: owner?.name ?? 'حساب محذوف',
        ownerEmail: owner?.email ?? '',
      };
    });
  res.json({ tickets: list, total: list.length });
});

const replySchema = z.object({
  status: z.enum(['open', 'in_progress', 'resolved', 'closed']),
  reply: z.string().trim().min(3).max(1000).optional(),
});

/** الحالة كما تُكتب في إشعار صاحب التذكرة — لا مفتاح خادم خام في نصّه. */
function statusLabelAr(status: SupportTicketRecord['status']): string {
  switch (status) {
    case 'open':
      return 'مفتوحة';
    case 'in_progress':
      return 'قيد المعالجة';
    case 'resolved':
      return 'محلولة';
    case 'closed':
      return 'مغلقة';
  }
}

/**
 * رد الدعم. بلا هذا المسار تُقرأ التذاكر ولا يُجاب صاحبها أبداً، فتبقى
 * «مفتوحة» إلى الأبد وتكون شاشة «تذاكري» عرضاً لحالة ميتة.
 */
router.patch(
  '/tickets/:id/status',
  requireAuth,
  requireRole('admin'),
  (req: AuthedRequest, res) => {
    const parsed = replySchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ message: 'بيانات الرد غير صحيحة' });
      return;
    }
    const ticket = tickets.find((t) => t.id === String(req.params.id));
    if (!ticket) {
      res.status(404).json({ message: 'التذكرة غير موجودة' });
      return;
    }
    ticket.status = parsed.data.status;
    if (parsed.data.reply) {
      ticket.reply = parsed.data.reply;
      ticket.repliedAt = new Date().toISOString();
    }
    notifications.unshift({
      id: makeId('n'),
      userId: ticket.userId,
      title: 'رد من الدعم',
      body:
        parsed.data.reply ??
        `تحديث على تذكرتك «${ticket.subject}»: ${statusLabelAr(ticket.status)}`,
      icon: 'support',
      read: false,
      createdAt: new Date().toISOString(),
    });
    persist();
    logAudit(
      'ticket',
      `تحديث التذكرة ${ticket.id} إلى ${parsed.data.status}`,
      req.user?.id,
    );
    res.json({ ok: true, ticket, message: 'تم حفظ الرد' });
  },
);

export default router;
