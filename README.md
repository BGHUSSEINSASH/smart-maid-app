# شغّالتي — تطبيق خدمات منزلية

منصة متكاملة لحجز عاملات منزليات موثوقات.

## هيكل المشروع

```
/                   ← تطبيق Flutter (iOS / Android / Windows / Web)
├── lib/            ← كود Flutter
├── backend/        ← خادم Node.js + TypeScript
├── website/        ← موقع الويب (Next.js)
├── android/        ← مشروع Android
├── ios/            ← مشروع iOS
└── web/            ← Flutter Web build
```

## الروابط

| | الرابط |
|-|--------|
| 🌐 موقع الويب | https://smartmaid-website.vercel.app |
| 🔧 Backend API | https://smaidapi.vercel.app/api/v1/health |
| 📦 تحميل APK | https://github.com/BGHUSSEINSASH/smartmaid-app/releases |

## تشغيل التطبيق

```bash
flutter pub get
flutter run
```

## تشغيل الخادم

```bash
cd backend
npm install
npm run dev
```

## تشغيل الموقع

```bash
cd website
npm install
npm run dev
```

## حسابات التطوير (محلية فقط)

لا توجد حسابات منشورة في هذا المستودع. في التطوير المحلي فقط، وبعد ضبط
`DEV_SEED_PASSWORD` في بيئتك، تُنشأ حسابات تجريبية تلقائياً ببريد
`customer@example.com` و`worker@example.com` و`company@example.com`
بكلمة المرور التي تحددها أنت — ولا تعمل على الخادم المنشور إطلاقاً.
سجّل حسابك الحقيقي من شاشة التسجيل في التطبيق.

## ملاحظات المراجع (App Store / Google Play)

**نموذج الدفع:** الخدمة مساعدة منزلية فعلية يُدفع ثمنها نقداً لمقدّم الخدمة
بعد إتمام العمل. لا تُجمع بيانات بطاقة، ولا يُطبَّق In-App Purchase.

**الاختبار الكامل:**
1. سجّل حساب عميل → ابحث عن عاملة → أنشئ حجزاً
2. سجّل حساب عاملة (مختلف) → اقبل الطلب
3. أرسل رسالة من طرف لآخر
4. أنهِ المهمة وقيّم الخدمة
5. أبلغ عن رسالة أو تقييم (ضغطة مطوّلة على التقييم)
6. احذف الحساب: تعديل الملف الشخصي → حذف الحساب

**سياسة الخصوصية:** https://smartmaid-website.vercel.app/ar/privacy

**الدعم:** support@shaghalti.app

**ما لا يعمل في الإصدار الأول (v1):** البحث الصوتي، الاشتراكات المدفوعة،
الحجز السنوي، الدفع بالبطاقة، قاعدة بيانات دائمة على الخادم (Vercel serverless).
للإنتاج الكامل: انشر على Render باستخدام render.yaml المرفق.
