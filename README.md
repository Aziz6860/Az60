# NAVI — تطبيق لوجستي (Flutter + Supabase)

تطبيق جديد مكتوب بالكامل بـ **Flutter**، مبني على أساس التطبيق المرجعي (Kotlin) الموجود في `C:\NAVI` دون تعديله. واجهة التطبيق بالفرنسية لتطابق سوق مالي، والتوثيق بالعربية.

## ما الذي يعمل في التطبيق؟

- **الحسابات**: تسجيل/دخول تاجر أو سائق عبر Supabase Auth (الهاتف + كلمة مرور).
- **الخريطة**: `flutter_map` + OpenStreetMap (مجانية بدون مفاتيح API):
  - نقطة خضراء لموقع التاجر.
  - الشاحنات بعلامة شاحنة مع **تاج ذهبي**.
  - التريسيكل بعلامة مع **تاج أزرق**.
  - خط المسار بين التاجر وأقرب سائق متاح + المسافة بالكيلومتر.
- **الشحنات**: التاجر ينشر شحنة، السائق يراها ويقبلها، ثم يحدّث الحالة (بدء، وصول، تسليم).
- **الإشعارات**: `supabase_realtime_push` (بدون Firebase) — إشعارات عند قبول السائق، وصول الشاحنة، وتحديث حالة الشحنة.
- **إضافة سائق من لوحة التاجر**: البريد يُشتق من الهاتف: `${phone}@navi-driver.com` (بايل: `lib/services/supabase_service.dart` → `driverEmailForPhone`).

## ⚠️ خطوة إجبارية مرة واحدة: تجهيز Supabase

قاعدة البيانات الحالية ناقصة أعمدة ودوال الإشعارات. افتح **Supabase Dashboard → SQL Editor → New query**، والصق كامل محتوى:

```
supabase/setup_all.sql
```

ثم اضغط **Run**. هذا الملف يحتوي:

1. `0001_realtime_push.sql` الرسمي لحزمة `supabase_realtime_push v0.6.1`.
2. `0002_navi_schema.sql`: إضافة أعمدة `users.age`, `drivers.full_name/phone_number/vehicle_plate/is_online/current_lat/current_lon`, `trips.vehicle_type/driver_id`, وحقول الشحنة الكاملة، وسياسات RLS، ومشغّل إشعارات عند تغيّر حالة الشحنة.

> السكربت مصمم ليكون قابلًا للتشغيل المتكرر. إن ظهر أي خطأ في SQL Editor فأرسل نص الخطأ قبل إعادة المحاولة.

بدون هذه الخطوة: التطبيق يفتح ويعرض الخريطة، لكن التسجيل سيبقى معطلًا برسالة تحذير «Base de données à mettre à jour».

## ملف البيئة `.env`

الملف `.env` موجود محليًا ويحتوي فقط على قيم **عامة** (لا مفاتيح سرية):

```env
SUPABASE_URL=https://<project-ref>.supabase.co
SUPABASE_ANON_KEY=<sb_publishable_...>
```

انسخ `.env.example` عند إعداد جهاز آخر. لا تضع أبدًا `service_role` أو `sb_secret` داخل التطبيق.

## التشغيل والبناء

```powershell
cd C:\NAVI-Flutter
flutter pub get
flutter analyze
flutter test
flutter run -d <device-id>

# أو APK تجريبي:
flutter build apk --debug
```

مخرجات APK: `build/app/outputs/flutter-apk/app-debug.apk`.

## إضافة سائق (Add Driver)

من حساب **تاجر**: تبويب **Chauffeurs** → املأ اسم السائق، هاتفه، نوع المركبة، اللوحة، كلمة مرور أولية، ثم **كلمة مرور التاجر**.

- يُنشأ حساب Auth بالبريد المشتق من الهاتف (مثال: الهاتف `76 54 32 10` → `22376543210@navi-driver.com`).
- تُضاف صفوف `users` و`drivers` و`trips` (سائق متاح على الخريطة).
- تُستعاد جلسة التاجر تلقائيًا باستخدام كلمة مروره التي أُدخلت في النموذج فقط (لا تُحفظ ولا تُسجَّل). لا حاجة لمفتاح `service_role`.
- يظهر بريد السائق وكلمة مروره في نافذة نجاح لتسليمهما له.

بديل: يمكن للسائق التسجيل بنفسه من الشاشة الأولى باختيار «Je suis un Chauffeur».

## الإشعارات

1. بعد تسجيل الدخول يُطلب إذن الإشعارات ويُسجَّل الجهاز في `realtime_push_register` ثم يعمل `SupabaseRealtimePush.start`.
2. عند تغيير حالة الشحنة (`ACCEPTED` / `IN_TRANSIT` / `ARRIVED` / `DELIVERED`) يُنفَّذ المشغّل `navi_shipments_notify`، الذي يستدعي `realtime_push_send` لإرسال إشعار للتاجر.
3. يمكن اختبار الإشعار من تبويب **Profil → Envoyer une notification de test**.

ملاحظة: الإشعارات تعمل على Android 7.0+، وتحتاج إذن الإشعارات. لاستقبال أسرع مع الشاشة مطفأة استخدم زر «Améliorer la réception (batterie)».

## التكافل — Backhaul Sharing

ميزة جديدة متاحة للتاجر من تبويب **Backhaul** (أيقونة المصافحة) في شريط التنقل:

- البحث عن الرحلات المتاحة حسب مسار محدد (الافتراضي: **Kadiolo → Sikasso**).
- كل بطاقة تعرض: اسم السائق، نوع المركبة واللوحة، وقت الانطلاق، السعة الكلية/المشغولة/المتبقية بالكيلوغرام، والسعر لكل كجم.
- إدخال الوزن المطلوب بالكيلوغرام والضغط على **Réserver**.
- الحجز يتم عبر دالة Supabase ‏`book_backhaul_capacity` (ذرّية باستخدام `FOR UPDATE`):
  - `available_capacity = available_capacity - weight`
  - `occupied_capacity = occupied_capacity + weight`
  - إذا أصبحت السعة المتبقية صفرًا يصبح `status = 'full'`، وإلا يبقى `available`.
  - يُرفض الحجز إذا تجاوز الوزن السعة المتاحة أو كان الطريق ممتلئًا، ولا يمكن الحجز دون تسجيل الدخول.
- أُضيفت الأعمدة إلى جدول `trips` الموجود عبر الترحيل `supabase/migrations/0003_backhaul_sharing.sql`: `origin`, `departure_time`, `total_capacity`, `occupied_capacity`, `available_capacity`, `price_per_kg`.
- أُدرجت رحلتان تجريبيتان على مسار Kadiolo → Sikasso: شاحنة (Moussa Sanogo، 6 000 كجم متاحة، 250 FCFA/كجم) وتريسيكل (Bakary Coulibaly، 400 كجم متاحة، 120 FCFA/كجم).

> الترحيل `0003_backhaul_sharing.sql` مُضمَّن الآن في `supabase/setup_all.sql`، ومطبَّق على مشروع Supabase الحالي.

## الخريطة والشاحنات المتحركة

- شاشة الخريطة (تبويب **Carte**) تستخدم OpenStreetMap عبر `flutter_map` و`latlong2`، ومركزها الافتراضي منطقة **كاديولو / زيجوا** (تقريبًا 10.535°N, -6.695°W).
- أُضيف زر **Plein écran** داخل بطاقة «Chauffeur le plus proche» لفتح الخريطة كاملة الشاشة مع زر رجوع.
- الألوان: علامة خضراء للتاجر، **علامات ذهبية للشاحنات**، **علامات زرقاء للتريسيكل**، وخط مسار أزرق داكن بين التاجر وأقرب سائق متاح مع المسافة.
- **شاحنة صغيرة متحركة** (أيقونة شاحنة ذهبية) تتحرك بشكل مستمر من نقطة A (موقع التاجر) إلى نقطة B (أقرب سائق) على طول خط المسار باستخدام `AnimationController` (مدة الدورة 10 ثوانٍ).
- أذونات الموقع `ACCESS_FINE_LOCATION` و`ACCESS_COARSE_LOCATION` موجودة في `android/app/src/main/AndroidManifest.xml`، وزر «Ma position» يطلب الإذن ويحرّك الكاميرا إلى موقع المستخدم.
- الحزمتان `flutter_map` و`latlong2` كانتا مضافتين مسبقًا في `pubspec.yaml`.

## بنية المشروع

```
lib/
  main.dart                     تشغيل التطبيق + استعادة الجلسة
  config.dart                   قراءة .env
  theme.dart                    الهوية البصرية (أزرق/ذهبي)
  models/                       AppUser, DriverTrip, Shipment
  services/supabase_service.dart      كل استعلامات Supabase والمصادقة
  services/notification_service.dart  تفعيل/إيقاف إشعارات Supabase Realtime
  screens/auth_screen.dart      الترحيب + تسجيل/دخول
  screens/home_shell.dart       شريط التنقل (Carte, Expéditions, Chauffeurs, Profil)
  screens/map_screen.dart       خريطة OSM + العلامات + المسار
  screens/shipments_screen.dart الشحنات + قبول/تحديث الحالة
  screens/create_shipment_screen.dart
  screens/add_driver_screen.dart
  screens/backhaul_screen.dart  شاشة التكافل (بحث + بطاقات + حجز)
  screens/profile_screen.dart
  widgets/vehicle_marker.dart   علامات التاجر/الشاحنة/التريسيكل
  models/backhaul_trip.dart     نموذج رحلة Backhaul
supabase/
  migrations/0001_realtime_push.sql
  migrations/0002_navi_schema.sql
  migrations/0003_backhaul_sharing.sql
  setup_all.sql                 ← شغّله في SQL Editor
```

## نصائح أمان

- مفاتيح `sb_publishable_...` عامة بطبيعتها، الحماية الحقيقية تأتي من سياسات RLS المطبقة في SQL.
- لا تُدرج أي مفتاح سري في التطبيق أو في Git.
- ملف `.env` مستثنى من Git.
- في الإنتاج يُفضّل إنشاء Edge Function بخادم آمن لإضافة السائقين إن أردت ألا يُدخل التاجر كلمة مروره مرة أخرى؛ النسخة الحالية لا تستخدم أي مفتاح سري إطلاقًا.
