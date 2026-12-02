import { Router } from 'express';
import { z } from 'zod';
import {
  findUserById,
  persist,
  users,
  type KycStatus,
} from '../store';
import { requireAuth, requireRole, type AuthedRequest } from '../middleware/auth';

import { logAudit } from './audit';

const router = Router();

/// رقم بطاقة الوطنية العراقية (INI): أحد عشر رقماً.
const NATIONAL_ID = /^\d{11}$/;

const kycSchema = z.object({
  fullName: z.string().min(2),
  nationalId: z.string(),
  selfieUrl: z.string().url().optional(),
});

function maskNationalId(id: string): string {
  return `${id.slice(0, 4)}****${id.slice(-4)}`;
}

router.post('/verify', requireAuth, (req: AuthedRequest, res) => {
  const user = findUserById(req.user!.id);
  if (!user) {
    res.status(404).json({ error: 'المستخدم غير موجود' });
    return;
  }
  const parsed = kycSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'بيانات غير صحيحة' });
    return;
  }
  if (!NATIONAL_ID.test(parsed.data.nationalId)) {
    res.status(400).json({
      error: 'رقم البطاقة الوطنية يجب أن يكون أحد عشر رقماً',
    });
    return;
  }
  // الطلب لا يُقبل twice وهو قيد المراجعة، وإلا فُسحت الطوابير على فريق الجودة.
  if (user.kyc?.status === 'pending') {
    res.status(409).json({ error: 'طلبك قيد المراجعة حالياً' });
    return;
  }
  if (user.name.trim() !== parsed.data.fullName.trim()) {
    res.status(400).json({
      error: 'الاسم يجب أن يطابق اسمك في بطاقة الوطنية كما هو مسجّل في حسابك',
    });
    return;
  }

  user.kyc = {
    nationalIdMasked: maskNationalId(parsed.data.nationalId),
    status: 'pending',
    submittedAt: new Date().toISOString(),
  };
  persist();
  res.json({ ok: true, message: 'تم إرسال بيانات التحقق — ستتم المراجعة خلال 24 ساعة' });
});

router.get('/status', requireAuth, (req: AuthedRequest, res) => {
  const record = findUserById(req.user!.id)?.kyc;
  if (!record) {
    res.json({ verified: false, status: 'none' });
    return;
  }
  res.json({
    verified: record.status === 'approved',
    status: record.status,
    submittedAt: record.submittedAt,
  });
});

/// قرار الإدارة على طلب عاملة — لا يوجد مسار آخر يغيّر الحالة، فبدونه يبقى
/// كل الطلب معلّقاً إلى الأبد رغم أن الواجهة تعد المراجعة خلال 24 ساعة.
router.patch(
  '/:userId/decision',
  requireAuth,
  requireRole('admin'),
  (req: AuthedRequest, res) => {
    const decision = z
      .object({ status: z.enum(['approved', 'rejected']) })
      .safeParse(req.body);
    if (!decision.success) {
      res.status(400).json({ error: 'بيانات غير صحيحة' });
      return;
    }
    const target = users.find((u) => u.id === req.params.userId);
    if (!target?.kyc) {
      res.status(404).json({ error: 'لا يوجد طلب تحقق لهذا المستخدم' });
      return;
    }
    target.kyc.status = decision.data.status as KycStatus;
    persist();
    logAudit(
      decision.data.status === 'approved' ? 'done' : 'cancel',
      `قرار التحقق ${decision.data.status} للمستخدم ${target.name}`,
      req.user?.id,
    );
    res.json({ userId: target.id, status: target.kyc.status });
  },
);

/// قائمة الطلبات المعلّقة للإدارة — الأرقام المقنّعة فقط.
router.get(
  '/pending',
  requireAuth,
  requireRole('admin'),
  (_req: AuthedRequest, res) => {
    res.json({
      records: users
        .filter((u) => u.kyc)
        .map((u) => ({
          userId: u.id,
          name: u.name,
          role: u.role,
          status: u.kyc!.status,
          nationalIdMasked: u.kyc!.nationalIdMasked,
          submittedAt: u.kyc!.submittedAt,
        })),
    });
  },
);

export default router;
