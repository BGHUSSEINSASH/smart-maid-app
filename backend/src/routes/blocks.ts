import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthedRequest } from '../middleware/auth';
import { blocks, findUserById, makeId, persist } from '../store';

const router = Router();

/**
 * حظر مستخدم (Apple 1.2 / Play UGC): يخفي المحادثة، يمنع رسالة جديدة،
 * ويمنع حجزاً جديداً بين الطرفين. لا يمكن حظر الإدارة.
 */

const blockSchema = z.object({ userId: z.string().min(1) });

router.get('/', requireAuth, (req: AuthedRequest, res) => {
  const mine = blocks
    .filter((b) => b.blockerId === req.user!.id)
    .map((b) => {
      // الاسم مطلوب في واجهة «من حظرته؟» — بلاّه يظهر المعرّف الخام.
      const blocked = findUserById(b.blockedId);
      return {
        userId: b.blockedId,
        name: blocked?.name ?? 'حساب محذوف',
        role: blocked?.role ?? 'customer',
        createdAt: b.createdAt,
      };
    });
  res.json({ blocked: mine });
});

router.post('/', requireAuth, (req: AuthedRequest, res) => {
  const parsed = blockSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'بيانات غير صحيحة' });
    return;
  }
  const target = findUserById(parsed.data.userId);
  if (!target) {
    res.status(404).json({ message: 'المستخدم غير موجود' });
    return;
  }
  if (target.id === req.user!.id) {
    res.status(400).json({ message: 'لا يمكنك حظر نفسك' });
    return;
  }
  if (target.role === 'admin') {
    res.status(400).json({ message: 'لا يمكن حظر فريق الإدارة' });
    return;
  }
  const exists = blocks.some(
    (b) => b.blockerId === req.user!.id && b.blockedId === target.id,
  );
  if (!exists) {
    blocks.push({
      blockerId: req.user!.id,
      blockedId: target.id,
      createdAt: new Date().toISOString(),
    });
    persist();
  }
  res.status(201).json({ ok: true, blocked: target.id });
});

router.delete('/:userId', requireAuth, (req: AuthedRequest, res) => {
  const before = blocks.length;
  for (let i = blocks.length - 1; i >= 0; i--) {
    const b = blocks[i];
    if (b.blockerId === req.user!.id && b.blockedId === String(req.params.userId)) {
      blocks.splice(i, 1);
    }
  }
  if (blocks.length !== before) persist();
  res.json({ ok: true });
});

export default router;
