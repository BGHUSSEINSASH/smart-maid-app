import { Router } from 'express';
import { coupons } from '../store';
import { tokenFromRequest, resolveTokenUser } from '../middleware/auth';
import { checkCoupon, consumeCoupon } from '../services/coupons';

const router = Router();

router.get('/', (_req, res) => {
  // العروض الموقوفة أو المستنفدة لا تُعرض على العميل.
  res.json({
    coupons: coupons.filter(
      (c) =>
        c.isActive !== false &&
        (c.maxUses === undefined || (c.usedCount ?? 0) < c.maxUses),
    ),
  });
});

/**
 * التحقق من الكوبون على الخادم — يشمل كوبونات المنصة وكوبونات النقاط.
 * الشروط (حد أدنى، حجز أول، ملكية الكوبون) تُفرض هنا لا في الواجهة.
 * الأرقام بالدولار (وحدة الخزن)؛ التطبيق وحده يقرّر عملة العرض.
 */
router.post('/apply', (req, res) => {
  const code = String(req.body?.code ?? '');
  const total = Number(req.body?.total ?? 0);
  const user = resolveTokenUser(tokenFromRequest(req));
  const check = checkCoupon(code, user?.id, total);

  if (!check.ok) {
    const notFound = check.message === 'الكوبون غير موجود أو منتهي';
    res.status(notFound ? 404 : 400).json({
      message: check.message,
      ...(check.minTotal === undefined ? {} : { minTotal: check.minTotal }),
    });
    return;
  }

  res.json({ ...check.coupon, discount: check.discount });
});

/** تعليم كوبون النقاط كمستهلك — تُستهلك كوبونات المنصة عند إنشاء الحجز. */
router.post('/consume', (req, res) => {
  const code = String(req.body?.code ?? '');
  const user = resolveTokenUser(tokenFromRequest(req));
  consumeCoupon(code, user?.id);
  res.json({ ok: true });
});

export default router;
