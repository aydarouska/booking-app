<div align="center">

# 📅 Hagzy — حجزي

**Booking app for clinics, salons and sports courts, with a built-in No-Show Shield.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)
![Supabase](https://img.shields.io/badge/Supabase-Postgres%20%7C%20Auth%20%7C%20Realtime-3ECF8E?logo=supabase)
![State](https://img.shields.io/badge/state-Riverpod-5B3CC4)
[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
![License](https://img.shields.io/badge/license-All%20rights%20reserved-lightgrey)

[English](#english) · [العربية](#arabic)

</div>

## 🚀 Live demo

| | |
|---|---|
| 🌐 **Demo page** | **[aydarouska.github.io/booking-app](https://aydarouska.github.io/booking-app/)** |
| 🖥️ Web version (customer + owner dashboard) | [Open in the browser](https://aydarouska.github.io/booking-app/app/) |
| 📱 Android app | [Download APK](https://aydarouska.github.io/booking-app/download/hagzy.apk) |

The app opens in **English**; switch to **Arabic** from the EN / ع button, and the whole layout flips to right-to-left.

Demo accounts (password `Demo@12345`): `customer@demo.app` (customer) · `owner@demo.app` (owner of the 3 demo places). The login screen also has one-tap **As a customer / As a business owner** buttons.

<p align="center">
  <img src="docs/screenshots/explore.jpg" width="23%" alt="Explore">
  <img src="docs/screenshots/booking.jpg" width="23%" alt="Choose a time">
  <img src="docs/screenshots/dashboard.jpg" width="23%" alt="Owner dashboard">
  <img src="docs/screenshots/explore-ar.jpg" width="23%" alt="Arabic, right-to-left">
</p>

---

<a id="english"></a>

## Overview

No-shows cost small businesses money. A flat deposit for everyone punishes loyal customers, and no deposit leaves the owner unprotected. Hagzy adapts the deposit to each customer's track record and offers cancelled slots to the waitlist automatically.

## ✨ Features

**Customers**
- Browse places by type, search by name or area
- English and Arabic, with the choice remembered on the device
- Day strip with available slots grouped by time of day
- Local reminders 1 day and 2 hours before the appointment
- Reviews, allowed only after a completed booking
- Live in-app notifications

**Business owners**
- Dashboard: bookings, revenue, no-show rate, daily chart and peak hours
- Mark attendance and confirm deposits
- One-step setup with default services and working hours
- Multiple resources per business (doctors, stylists, courts)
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
├── migrations/  schema, functions, RLS, scheduled jobs, hardening, English content
└── tests/       end-to-end SQL scenario
test/            Dart unit tests
```

**Stack:** Flutter (Material 3, LTR and RTL) · Riverpod · go_router · Supabase · pg_cron · fl_chart · flutter_local_notifications

## 🚀 Getting started

1. Create a Supabase project and run the files in `supabase/migrations/` in order (`0001` → `0006`) from the SQL Editor.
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

## 🇪🇬 بالعربي

### المشروع ده بتاع إيه؟

**حجزي** تطبيق حجوزات للعيادات والصالونات والملاعب. العميل بيحجز ميعاده من الموبايل، وصاحب المكان بيدير شغله من لوحة تحكم.

### بيحل أنهي مشكلة؟

العميل اللي يحجز ومايجيش. لو خدت عربون من الكل هتطفّش العميل الملتزم، ولو ماخدتش خالص هتخسر الميعاد. عشان كده عملنا **🛡️ درع الغياب**:

- **درجة التزام** من 100 لكل عميل، من آخر 20 حجز ليه.
- **عربون على قد الالتزام:** 80 أو أكتر مفيش عربون، ومن 50 لـ 79 العربون الأساسي، وأقل من 50 نص السعر (أو العربون الأساسي لو أكبر).
- **قائمة انتظار ذكية:** لو حد لغى، الميعاد بيتعرض على أول واحد مستني، ومعاه 15 دقيقة يأكد.

### جرّبه على طول

- **صفحة التجربة:** [aydarouska.github.io/booking-app](https://aydarouska.github.io/booking-app/)
- **نسخة الويب:** [افتحها من المتصفح](https://aydarouska.github.io/booking-app/app/)
- **تطبيق أندرويد:** [حمّل الـ APK](https://aydarouska.github.io/booking-app/download/hagzy.apk)
- **حسابات التجربة** (الباسورد `Demo@12345`): `customer@demo.app` للعميل، و`owner@demo.app` لصاحب المكان. وفي شاشة الدخول زرارين تدخل بيهم بضغطة واحدة.

### المميزات باختصار

- إنجليزي وعربي: التطبيق بيفتح بالإنجليزي، وتقدر تقلبه عربي من زرار EN / ع.
- مستحيل نفس الميعاد يتحجز مرتين، لأن قاعدة البيانات نفسها بترفض.
- تذكير قبل الميعاد بيوم وبساعتين.
- التقييم للي جه فعلاً بس.
- إحصائيات لصاحب المكان: الإيراد ونسبة الغياب وأوقات الزحمة.

### إزاي تشغّله؟

</div>

```bash
flutter pub get
flutter run --dart-define-from-file=env.json
```

<div dir="rtl">

المفاتيح مش موجودة في الكود. انسخ `env.example.json` لملف اسمه `env.json` وحط فيه رابط مشروع Supabase والـ anon key بتوعك (الملف ده عليه gitignore فمش هيترفع)، وبعدين شغّل `flutter run --dart-define-from-file=env.json`. باقي الخطوات في [Getting started](#english) اللي فوق.

### ليه المنطق في قاعدة البيانات؟

عشان لو حد لعب في التطبيق مايقدرش يهرب من العربون أو يحجز ميعاد محجوز. التطبيق بيطلب، والسيرفر هو اللي بيقرر.

### الرخصة

الكود متاح للعرض والتقييم بس، وكل الحقوق محفوظة. ماينفعش حد ياخده أو يستخدمه من غير إذن. التفاصيل في ملف [LICENSE](LICENSE).

</div>
