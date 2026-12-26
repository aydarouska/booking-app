<div align="center">

<img src="web/icons/Icon-512.png" width="96" alt="Hagzy icon">

# Hagzy — حجزي

**Booking app for clinics, salons, courts, spas and gyms, with a built-in No-Show Shield.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)
![Supabase](https://img.shields.io/badge/Supabase-Postgres%20%7C%20Auth%20%7C%20Realtime-3ECF8E?logo=supabase)
![State](https://img.shields.io/badge/state-Riverpod-5B3CC4)
[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![iOS](../../actions/workflows/ios.yml/badge.svg)](../../actions/workflows/ios.yml)
![License](https://img.shields.io/badge/license-All%20rights%20reserved-lightgrey)

[English](#english) · [العربية](#arabic)

</div>

<a id="english"></a>

# English

## 🌍 Live demo

| | |
|---|---|
| 🌐 **Demo page** | **[aydarouska.github.io/booking-app](https://aydarouska.github.io/booking-app/)** |
| 🖥️ Web version (customer + owner dashboard) | [Open in the browser](https://aydarouska.github.io/booking-app/app/) |
| 📱 Android app | [Download APK](https://aydarouska.github.io/booking-app/download/hagzy.apk) |
| 🍎 iPhone app | Same code, built and run on an iPhone simulator by [GitHub Actions](../../actions/workflows/ios.yml). Not on the App Store yet |

The app opens in **English**; switch to **Arabic** from the EN / ع button, and the whole layout flips to right-to-left.

Demo accounts (password `Demo@12345`): `customer@demo.app` (customer) · `owner@demo.app` (owner of the 10 demo places). The login screen also has one-tap **As a customer / As a business owner** buttons.

The demo is set in **Madrid**: hospitals, clinics, hairdressers, padel and football courts, a hammam and a gym. All places, people and phone numbers are fictional.

<p align="center">
  <img src="docs/screenshots/explore.jpg" width="23%" alt="Explore">
  <img src="docs/screenshots/booking.jpg" width="23%" alt="Choose a time">
  <img src="docs/screenshots/dashboard.jpg" width="23%" alt="Owner dashboard">
  <img src="docs/screenshots/explore-ar.jpg" width="23%" alt="Arabic, right-to-left">
</p>

## Overview

No-shows cost small businesses money. A flat deposit for everyone punishes loyal customers, and no deposit leaves the owner unprotected. Hagzy adapts the deposit to each customer's track record and offers cancelled slots to the waitlist automatically.

## ✨ Features

**Customers**
- Browse five categories (medical, salons, courts, spa, fitness), search by name or area
- Times shown in the venue's own time zone and prices in its currency
- English and Arabic, with the choice remembered on the device
- Day strip with available slots grouped by time of day
- Local reminders 1 day and 2 hours before the appointment
- Reviews, allowed only after a completed booking
- Live in-app notifications

**Business owners**
- Dashboard: bookings, revenue, no-show rate, daily chart and peak hours
- Mark attendance and confirm deposits
- One-step setup with default services and working hours
- Multiple resources per business (doctors, stylists, courts, rooms, trainers)
- Working hours that run past midnight

## 🛡️ No-Show Shield

**1. Reliability score (0–100)**, from the customer's last 20 relevant bookings:

```
score = 70 + min(completed, 15) × 2 − no_shows × 25 − late_cancellations × 10
```

New customers start at 70. A cancellation is "late" when made less than 3 hours before the appointment.

**2. Smart deposit** (the owner can also set it to `off` or `always`):

| Score | Deposit |
|---|---|
| 80 – 100 | None |
| 50 – 79 | Business base deposit |
| 0 – 49 | 50% of the price, or the base deposit if higher |

The deposit never exceeds the service price.

**3. Waitlist rescue:** a cancelled slot is offered to the first person waiting, who has 15 minutes to accept before expiry.

## 🏗️ Architecture

Booking rules live **in the database** as Postgres functions, so a modified client can't skip them. Double booking is blocked by an `EXCLUDE` constraint over time ranges, and access is controlled with Row Level Security.

```
lib/
├── core/        l10n (EN/AR), theme, router, notifications, shared widgets
├── data/        models and repositories (all Supabase calls)
├── domain/      pure logic covered by unit tests
├── providers/   Riverpod providers
└── features/    auth, home, business, booking, my_bookings, notifications, owner, profile
supabase/
├── migrations/     schema, functions, RLS, scheduled jobs, hardening, English content, currency and time zones
├── seed_demo.sql   the 10 demo places in Madrid
└── tests/          end-to-end SQL scenario
test/            Dart unit tests
```

**Stack:** Flutter (Material 3, LTR and RTL) · Riverpod · go_router · Supabase · pg_cron · fl_chart · flutter_local_notifications

## 🚀 Getting started

1. Create a Supabase project and run the files in `supabase/migrations/` in order (`0001` → `0007`) from the SQL Editor. Optional: to load the demo places, sign up as an owner with `owner@demo.app`, then run `supabase/seed_demo.sql`.
2. Copy `env.example.json` to `env.json` and fill in your project URL and anon key (`env.json` is git-ignored, so your keys never get committed).
3. Run:

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

### Try the full flow
1. Sign up as an **owner** and add a business.
2. Sign up as a **customer** on another device and book a slot.
3. With a third account, open the fully booked day and join the waitlist.
4. Cancel the first booking: the third account gets the offer. Confirm it.

## 🧪 Tests

```bash
flutter test
```

The database scenario is in `supabase/tests/`.

`integration_test/` runs the whole app on a simulator or emulator (sign in, both languages, dashboard, booking) against a small fake server, so it needs no keys:

```bash
flutter test integration_test --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_ANON_KEY=test
```

## 🍎 iPhone

Android and iPhone share one codebase; only the packaging differs. Building for iPhone needs a Mac with Xcode, and [`ios.yml`](.github/workflows/ios.yml) does it on a GitHub-hosted one, then saves screenshots from the simulator. Installing on a real iPhone or publishing also needs signing with an Apple Developer account:

<p align="center">
  <img src="../../raw/ios-screenshots/1-login.jpg" width="23%" alt="iPhone: sign in">
  <img src="../../raw/ios-screenshots/4-explore.jpg" width="23%" alt="iPhone: explore">
  <img src="../../raw/ios-screenshots/6-times.jpg" width="23%" alt="iPhone: choose a time">
  <img src="../../raw/ios-screenshots/7-booked.jpg" width="23%" alt="iPhone: booked, asking to send reminders">
</p>

```bash
flutter build ipa --dart-define-from-file=env.json
```

## 🗺️ Roadmap
- Online deposit payment (Paymob)
- Editing working hours in the app
- Photo upload for owners
- Server push notifications

## 📷 Credits
Demo photos: [Unsplash](https://unsplash.com/license). Fonts: Inter and IBM Plex Sans Arabic (SIL Open Font License, see `assets/fonts/`).

## 📄 License
Copyright © 2026 aydarouska. **All rights reserved.** The code is public for portfolio and evaluation only; see [LICENSE](LICENSE). For licensing or hiring, contact me through GitHub.

---

<a id="arabic"></a>

<div dir="rtl">

# العربية

## 🌍 جرّبه على طول

- **صفحة التجربة:** [aydarouska.github.io/booking-app](https://aydarouska.github.io/booking-app/)
- **نسخة الويب** (العميل ولوحة صاحب المكان): [افتحها من المتصفح](https://aydarouska.github.io/booking-app/app/)
- **تطبيق أندرويد:** [حمّل الـ APK](https://aydarouska.github.io/booking-app/download/hagzy.apk)
- **تطبيق الآيفون:** نفس الكود، وبيتبني ويتجرّب على محاكي آيفون من [GitHub Actions](../../actions/workflows/ios.yml). لسه مش على الـ App Store.

التطبيق بيفتح **بالإنجليزي**، وتقدر تقلبه **عربي** من زرار EN / ع، والشاشة كلها بتتقلب من اليمين للشمال.

حسابات التجربة (الباسورد `Demo@12345`): `customer@demo.app` للعميل، و`owner@demo.app` لصاحب الـ 10 أماكن. وفي شاشة الدخول زرارين تدخل بيهم بضغطة واحدة.

أماكن التجربة كلها في **مدريد**: مستشفيات وعيادات وكوافيرات وملاعب بادل وكورة وحمّام وجيم. الأماكن والأشخاص وأرقام التليفون كلها وهمية.

## الفكرة

العميل اللي يحجز ومايجيش بيخسّر المكان فلوس. لو خدت عربون من الكل هتطفّش العميل الملتزم، ولو ماخدتش خالص هتخسر الميعاد. حجزي بيحدد العربون على حسب التزام كل عميل، ولو حد لغى بيعرض ميعاده على قائمة الانتظار لوحده.

## ✨ المميزات

**للعميل**
- خمس أنواع أماكن (طبي، صالونات، ملاعب، سبا، لياقة)، وبحث بالاسم أو المنطقة.
- المواعيد بتوقيت المكان نفسه، والأسعار بعملته.
- إنجليزي وعربي، والتطبيق بيفتكر اختيارك.
- شريط أيام، والمواعيد المتاحة متقسمة صبح وضهر وبالليل.
- تذكير قبل الميعاد بيوم وبساعتين.
- التقييم للي جه فعلاً بس.
- إشعارات لحظية جوه التطبيق.

**لصاحب المكان**
- لوحة تحكم: الحجوزات والإيراد ونسبة الغياب ورسم يومي وأوقات الذروة.
- تسجيل مين جه ومين ماجاش، وتأكيد العربون.
- إضافة مكان في خطوة واحدة بخدمات ومواعيد جاهزة.
- أكتر من دكتور أو كوافير أو ملعب أو غرفة أو مدرب في نفس المكان.
- مواعيد شغل ممكن تعدّي نص الليل.

## 🛡️ درع الغياب

**1. درجة الالتزام (من 0 لـ 100)** من آخر 20 حجز للعميل:

</div>

```
score = 70 + min(completed, 15) × 2 − no_shows × 25 − late_cancellations × 10
```

<div dir="rtl">

يعني العميل الجديد بيبدأ من 70، وكل حجز حضره بيزوّد 2 (لحد 15 حجز)، وكل غياب بينقّص 25، وكل إلغاء متأخر بينقّص 10. الإلغاء بيتحسب متأخر لو فاضل أقل من 3 ساعات على الميعاد.

**2. العربون الذكي** (وصاحب المكان يقدر يلغيه أو يثبّته على الكل):

| الدرجة | العربون |
|---|---|
| من 80 لـ 100 | مفيش |
| من 50 لـ 79 | العربون الأساسي للمكان |
| من 0 لـ 49 | نص السعر، أو العربون الأساسي لو أكبر |

والعربون عمره ما يزيد عن سعر الخدمة.

**3. إنقاذ المواعيد:** الميعاد اللي اتلغى بيتعرض على أول واحد مستني، ومعاه 15 دقيقة يأكد قبل ما العرض ينتهي.

## 🏗️ المشروع مبني إزاي؟

قواعد الحجز كلها **جوه قاعدة البيانات** في دوال Postgres، فلو حد عدّل في التطبيق مايقدرش يهرب من العربون أو يحجز ميعاد محجوز. الحجز المزدوج ممنوع بقيد `EXCLUDE` على الوقت، والصلاحيات بـ Row Level Security.

- `lib/core` اللغتين والألوان والتنقل والإشعارات والأجزاء المشتركة.
- `lib/data` شكل البيانات وكل الكلام مع Supabase.
- `lib/domain` حسابات عليها اختبارات.
- `lib/features` الشاشات: الدخول، الرئيسية، المكان، الحجز، حجوزاتي، الإشعارات، لوحة التحكم، حسابي.
- `supabase/migrations` الجداول والدوال والصلاحيات والمهام الدورية.
- `supabase/seed_demo.sql` بيانات أماكن مدريد.

**الأدوات:** Flutter و Riverpod و go_router و Supabase و pg_cron و fl_chart و flutter_local_notifications.

## 🚀 إزاي تشغّله؟

1. اعمل مشروع على Supabase، وشغّل ملفات `supabase/migrations/` بالترتيب (من `0001` لـ `0007`) من الـ SQL Editor. لو عايز أماكن التجربة، سجّل حساب صاحب مكان بإيميل `owner@demo.app` وبعدها شغّل `supabase/seed_demo.sql`.
2. انسخ `env.example.json` لملف اسمه `env.json`، وحط فيه رابط مشروعك والـ anon key. الملف ده عليه gitignore فمش هيترفع.
3. شغّل:

</div>

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

<div dir="rtl">

### جرّب الدورة كاملة

1. سجّل كـ **صاحب مكان** وضيف مكانك.
2. سجّل كـ **عميل** من جهاز تاني واحجز ميعاد.
3. بحساب تالت، افتح يوم كله محجوز وادخل قائمة الانتظار.
4. الغي الحجز الأول، والعرض هيوصل للحساب التالت. أكّده.

## 🧪 الاختبارات

شغّل `flutter test` لاختبارات التطبيق، وسيناريو قاعدة البيانات في `supabase/tests/`.

وفي `integration_test/` اختبار بيشغّل التطبيق كله على محاكي (دخول، اللغتين، لوحة التحكم، حجز) مع سيرفر وهمي صغير، فمش محتاج مفاتيح.

## 🍎 نسخة الآيفون

الكود واحد للأندرويد والآيفون، والفرق في التغليف بس. بناء نسخة الآيفون محتاج جهاز Mac عليه Xcode، وملف `ios.yml` بيعمل ده على جهاز Mac من GitHub ويحفظ صور الشاشات من المحاكي. أما تنزيله على آيفون حقيقي أو نشره فمحتاج توقيع بحساب Apple Developer، وبعدها الأمر ده:

</div>

```bash
flutter build ipa --dart-define-from-file=env.json
```

<div dir="rtl">

## 🗺️ الجاي

- دفع العربون أونلاين (Paymob).
- تعديل مواعيد الشغل من التطبيق.
- رفع صور المكان.
- إشعارات من السيرفر.

## 📷 الصور والخطوط

صور التجربة من [Unsplash](https://unsplash.com/license)، والخطوط Inter و IBM Plex Sans Arabic برخصة SIL Open Font.

## 📄 الرخصة

كل الحقوق محفوظة © 2026 aydarouska. الكود متاح للعرض والتقييم بس، وماينفعش حد ياخده أو يستخدمه من غير إذن. التفاصيل في ملف [LICENSE](LICENSE)، وللشغل أو الترخيص كلمني على GitHub.

</div>
