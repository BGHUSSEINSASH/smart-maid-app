import {
  bookings,
  coupons,
  loyaltyCoupons,
  persist,
  type Coupon,
} from '../store';

export type CouponCheck =
  | { ok: true; coupon: Coupon; discount: number }
  | { ok: false; message: string; minTotal?: number };

const round2 = (n: number) => Math.round(n * 100) / 100;

/**
 * تقييم الكوبون على الخادم — كوبونات المنصة وكوبونات النقاط بنفس الشروط
 * (مفعّل، لم تستنفد حصّته، حجز أول، حد أدنى، ملكية). كل رسائل الرفض عربية
 * لأن العميل يعرضها كما هي.
 */
export function checkCoupon(
  rawCode: string,
  userId: string | undefined,
  subtotal: number,
): CouponCheck {
  const code = rawCode.trim().toUpperCase();
  if (!code || !Number.isFinite(subtotal) || subtotal <= 0) {
    return { ok: false, message: 'كود الخصم غير صحيح' };
  }

  const platform = coupons.find((c) => c.code === code);
  const loyalty = platform
    ? undefined
    : loyaltyCoupons.find(
        (c) => c.code === code && !c.used && (!userId || c.userId === userId),
      );

  if (!platform && !loyalty) {
    return { ok: false, message: 'الكوبون غير موجود أو منتهي' };
  }

  if (platform) {
    if (platform.isActive === false) {
      return { ok: false, message: 'هذا العرض متوقف حالياً' };
    }
    if (
      platform.maxUses !== undefined &&
      (platform.usedCount ?? 0) >= platform.maxUses
    ) {
      return { ok: false, message: 'انتهت حصّة هذا العرض' };
    }
  }

  const coupon: Coupon = platform ?? {
    code: loyalty!.code,
    title: 'خصم من النقاط',
    discountPercent: loyalty!.discountPercent,
    minTotal: loyalty!.minTotal,
  };

  if (coupon.firstBookingOnly && userId) {
    const hasBookings = bookings.some(
      (b) => b.userId === userId && b.status !== 'cancelled',
    );
    if (hasBookings) {
      return { ok: false, message: 'هذا العرض للحجز الأول فقط' };
    }
  }

  if (subtotal < coupon.minTotal) {
    return {
      ok: false,
      message: 'قيمة الحجز أقل من الحد الأدنى لهذا العرض',
      minTotal: coupon.minTotal,
    };
  }

  return {
    ok: true,
    coupon,
    discount: round2((subtotal * coupon.discountPercent) / 100),
  };
}

/** استهلاك الكوبون بعد إنشاء الحجز: عدّاد المنصة أو تعليم كوبون النقاط. */
export function consumeCoupon(
  rawCode: string,
  userId: string | undefined,
): void {
  const code = rawCode.trim().toUpperCase();
  const platform = coupons.find((c) => c.code === code);
  if (platform) {
    platform.usedCount = (platform.usedCount ?? 0) + 1;
    persist();
    return;
  }
  const loyalty = loyaltyCoupons.find(
    (c) => c.code === code && !c.used && (!userId || c.userId === userId),
  );
  if (loyalty) {
    loyalty.used = true;
    persist();
  }
}
