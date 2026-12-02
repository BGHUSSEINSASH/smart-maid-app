import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthedRequest } from '../middleware/auth';
import { addresses, makeId, persist } from '../store';

const router = Router();

router.get('/', requireAuth, (req: AuthedRequest, res) => {
  res.json({
    addresses: addresses.filter((a) => a.userId === req.user!.id),
  });
});

const upsertSchema = z.object({
  id: z.string().optional(),
  label: z.string().min(1).max(40),
  city: z.string().min(1).max(60),
  details: z.string().min(1).max(300),
  isDefault: z.boolean().optional(),
  // العنوان العراقي المُهيكَل — كلها اختيارية حتى لا تنكسر العناوين القديمة.
  district: z.string().max(60).optional(),
  street: z.string().max(80).optional(),
  alley: z.string().max(60).optional(),
  landmark: z.string().max(120).optional(),
  lat: z.number().min(-90).max(90).optional(),
  lon: z.number().min(-180).max(180).optional(),
});

const FIELD_LABELS: Record<string, string> = {
  label: 'التسمية',
  city: 'المدينة',
  details: 'تفاصيل العنوان',
  district: 'الحيّ',
  street: 'الشارع',
  alley: 'الزقاق',
  landmark: 'المعلم الدال',
  lat: 'خط العرض',
  lon: 'خط الطول',
};

router.post('/', requireAuth, (req: AuthedRequest, res) => {
  const parsed = upsertSchema.safeParse(req.body);
  if (!parsed.success) {
    // أي حقل بالضبط؟ رسالة عامة تُجبر المستخدم على التخمين.
    const field = String(parsed.error.issues[0]?.path[0] ?? '');
    res.status(400).json({
      message: `بيانات العنوان غير صحيحة — تحقق من ${
        FIELD_LABELS[field] ?? 'صحة الحقول'
      }`,
    });
    return;
  }
  const data = parsed.data;
  if (data.isDefault) {
    for (const a of addresses.filter((a) => a.userId === req.user!.id)) {
      a.isDefault = false;
    }
  }
  if (data.id) {
    const existing = addresses.find(
      (a) => a.id === data.id && a.userId === req.user!.id,
    );
    if (!existing) {
      res.status(404).json({ message: 'العنوان غير موجود' });
      return;
    }
    Object.assign(existing, data);
    persist();
    res.json(existing);
    return;
  }
  const address = {
    id: makeId('a'),
    userId: req.user!.id,
    label: data.label,
    city: data.city,
    details: data.details,
    district: data.district,
    street: data.street,
    alley: data.alley,
    landmark: data.landmark,
    lat: data.lat,
    lon: data.lon,
    isDefault: data.isDefault ?? addresses.filter((a) => a.userId === req.user!.id).length === 0,
  };
  addresses.push(address);
  persist();
  res.status(201).json(address);
});

router.delete('/:id', requireAuth, (req: AuthedRequest, res) => {
  const idx = addresses.findIndex(
    (a) => a.id === req.params.id && a.userId === req.user!.id,
  );
  if (idx < 0) {
    res.status(404).json({ message: 'العنوان غير موجود' });
    return;
  }
  addresses.splice(idx, 1);
  persist();
  res.json({ message: 'حُذف العنوان' });
});

export default router;
