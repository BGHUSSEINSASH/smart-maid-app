import { Router } from 'express';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';
import { findUserById, notifications, persist } from '../store';

const router = Router();

type Create = { recipientId: string; title: string; body?: string; icon?: string };

function isValid(body: unknown): body is Create {
  const b = body as Create;
  return (
    typeof b?.recipientId === 'string' &&
    b.recipientId.length >= 1 &&
    typeof b.title === 'string' &&
    b.title.length >= 1
  );
}

/** إشعار جديد — بوسّ منشئه (مقسم الموظف، الطرف الآخر، أو الإدارة). */
router.post('/', requireAuth, requireRole('admin'), (req: AuthedRequest, res) => {
  if (!isValid(req.body)) {
    res.status(400).json({ message: 'Invalid payload' });
    return;
  }
  const recipient = findUserById(req.body.recipientId);
  if (!recipient) {
    res.status(404).json({ message: 'المستلم غير موجود' });
    return;
  }
  const n = {
    id: `n_${Date.now()}`,
    recipientId: recipient.id,
    userId: recipient.id,
    creatorId: req.user!.id,
    title: req.body.title,
    body: req.body.body ?? '',
    icon: req.body.icon ?? '📌',
    read: false,
    createdAt: new Date().toISOString(),
  };
  notifications.push(n);
  persist();
  res.status(201).json(n);
});

/** إشعاراتي — الخاصة بالمستخدم (والمحتفظة بـ userId للتوافق). */
router.get('/', requireAuth, (req: AuthedRequest, res) => {
  const list = notifications
    .filter((n) => n.recipientId === req.user!.id || n.userId === req.user!.id)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  res.json({
    notifications: list,
    unread: list.filter((n) => !n.read).length,
  });
});

router.post('/:id/read', requireAuth, (req: AuthedRequest, res) => {
  const n = notifications.find(
    (x) =>
      x.id === req.params.id &&
      (x.recipientId === req.user!.id || x.userId === req.user!.id),
  );
  if (!n) {
    res.status(404).json({ message: 'الإشعار غير موجود' });
    return;
  }
  n.read = true;
  persist();
  res.json(n);
});

router.post('/read-all', requireAuth, (req: AuthedRequest, res) => {
  for (const n of notifications) {
    if (n.recipientId === req.user!.id || n.userId === req.user!.id) {
      n.read = true;
    }
  }
  persist();
  res.json({ message: 'عُلّمت كل الإشعارات كمقروءة' });
});

export default router;
