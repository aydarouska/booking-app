-- =====================================================================
-- حجزي (Hagzy) — الملف 1: الجداول الأساسية
-- شغّل الملفات بالترتيب: 0001 ثم 0002 ثم 0003 ثم 0004 من SQL Editor في Supabase
-- =====================================================================

-- btree_gist: إضافة بتخلينا نعمل قيد "منع التداخل" على عمود uuid وعمود فترة زمنية مع بعض
-- من غيرها مش هينفع نكتب exclude using gist (resource_id with =, ...)
create extension if not exists btree_gist;

-- ---------------------------------------------------------------------
-- 1) بيانات المستخدم (عميل أو صاحب مكان)
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text not null default '',
  phone       text,
  -- role: customer = عميل بيحجز، owner = صاحب عيادة/صالون/ملعب
  role        text not null default 'customer' check (role in ('customer','owner')),
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 2) الأماكن (عيادة / صالون / ملعب)
-- ---------------------------------------------------------------------
create table if not exists public.businesses (
  id              uuid primary key default gen_random_uuid(),
  owner_id        uuid not null references public.profiles(id) on delete cascade,
  name            text not null,
  type            text not null check (type in ('clinic','salon','court')),
  city            text not null default '',
  address         text not null default '',
  phone           text,
  image_url       text,
  -- slot_minutes: كل قد إيه يبدأ ميعاد جديد (مثلاً كل 30 دقيقة: 10:00، 10:30، 11:00...)
  slot_minutes    int  not null default 30 check (slot_minutes between 5 and 240),
  -- timezone: مهم جداً لأن مواعيد العمل مكتوبة بالتوقيت المحلي للمكان مش UTC
  timezone        text not null default 'Africa/Cairo',
  -- deposit_policy (سياسة العربون — جزء من ميزة "درع الغياب"):
  --   off    = مفيش عربون خالص
  --   smart  = العربون حسب درجة التزام العميل (الميزة الحصرية)
  --   always = عربون ثابت على الكل
  deposit_policy  text not null default 'smart' check (deposit_policy in ('off','smart','always')),
  base_deposit    numeric(10,2) not null default 50 check (base_deposit >= 0),
  -- طريقة دفع العربون اللي بتظهر للعميل (مثلاً رقم InstaPay أو فودافون كاش)
  deposit_instructions text,
  rating_avg      numeric(3,2) not null default 0,
  rating_count    int not null default 0,
  created_at      timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 3) الموارد: الدكتور / الكوافير / الملعب نفسه
-- ليه جدول منفصل؟ عشان صالون فيه 3 كوافيرات يقدر ياخد 3 حجوزات في نفس الساعة
-- كل مورد له جدول مواعيده الخاص، ومنع التداخل بيبقى على مستوى المورد
-- ---------------------------------------------------------------------
create table if not exists public.resources (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses(id) on delete cascade,
  name         text not null,
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 4) الخدمات: كشف / قص شعر / ساعة ملعب ... ولكل خدمة مدة وسعر
-- ---------------------------------------------------------------------
create table if not exists public.services (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses(id) on delete cascade,
  name              text not null,
  duration_minutes  int not null check (duration_minutes between 5 and 600),
  price             numeric(10,2) not null check (price >= 0),
  active            boolean not null default true,
  created_at        timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 5) مواعيد العمل لكل مورد
-- weekday بنفس ترقيم Postgres: 0 = الأحد، 1 = الاتنين ... 5 = الجمعة، 6 = السبت
-- لو end_time أصغر من start_time يبقى الشغل بيعدّي نص الليل (زي ملعب من 4 العصر لـ 2 الفجر)
-- ---------------------------------------------------------------------
create table if not exists public.working_hours (
  id           uuid primary key default gen_random_uuid(),
  resource_id  uuid not null references public.resources(id) on delete cascade,
  weekday      smallint not null check (weekday between 0 and 6),
  start_time   time not null,
  end_time     time not null,
  check (start_time <> end_time)
);

-- ---------------------------------------------------------------------
-- 6) الحجوزات — أهم جدول في المشروع
-- ---------------------------------------------------------------------
create table if not exists public.bookings (
  id              uuid primary key default gen_random_uuid(),
  business_id     uuid not null references public.businesses(id) on delete cascade,
  resource_id     uuid not null references public.resources(id) on delete cascade,
  service_id      uuid not null references public.services(id),
  customer_id     uuid not null references public.profiles(id) on delete cascade,
  starts_at       timestamptz not null,
  ends_at         timestamptz not null,
  -- حالات الحجز:
  --   pending_deposit = مستني العربون (بيتلغي لوحده بعد 30 دقيقة لو مااتدفعش)
  --   confirmed       = مؤكد
  --   cancelled       = اتلغى
  --   completed       = العميل جه والخدمة خلصت
  --   no_show         = العميل ماجاش (ده اللي بيقلل درجة التزامه)
  status          text not null default 'confirmed'
                  check (status in ('pending_deposit','confirmed','cancelled','completed','no_show')),
  price           numeric(10,2) not null default 0,
  deposit_amount  numeric(10,2) not null default 0,
  deposit_paid    boolean not null default false,
  -- source: app = حجز عادي، waitlist = ميعاد اتنقذ من قائمة الانتظار (بنعرضه في الإحصائيات)
  source          text not null default 'app' check (source in ('app','waitlist')),
  notes           text,
  cancelled_at    timestamptz,
  -- cancelled_by: مين اللي لغى؟ لو صاحب المكان هو اللي لغى، ماينفعش نحسبها على العميل
  cancelled_by    uuid references public.profiles(id),
  created_at      timestamptz not null default now(),
  check (ends_at > starts_at),

  -- =================================================================
  -- 🔒 قلب منع الحجز المزدوج:
  -- القيد ده بيقول لقاعدة البيانات: "ممنوع يبقى فيه حجزين لنفس المورد (resource_id with =)
  -- فتراتهم الزمنية متداخلة (&&)" — ده بيشتغل حتى لو اتنين ضغطوا "احجز" في نفس الملي ثانية،
  -- لأن قاعدة البيانات نفسها بترفض التاني، مش كود التطبيق.
  --
  -- tstzrange(starts_at, ends_at, '[)') معناها فترة "مقفولة من البداية ومفتوحة من النهاية":
  -- يعني حجز 10:00→10:30 وحجز 10:30→11:00 مش متداخلين (عشان 10:30 مش جوه الأول)
  -- لو استخدمنا '[]' كانوا هيتعتبروا متداخلين وده غلط.
  --
  -- where (...) معناها إن القيد بيطبق بس على الحجوزات الشغالة،
  -- فالحجز الملغي مابيمنعش حد تاني يحجز نفس الميعاد.
  -- =================================================================
  constraint bookings_no_overlap exclude using gist (
    resource_id with =,
    tstzrange(starts_at, ends_at, '[)') with &&
  ) where (status in ('pending_deposit','confirmed'))
);

create index if not exists bookings_customer_idx on public.bookings (customer_id, starts_at desc);
create index if not exists bookings_business_idx on public.bookings (business_id, starts_at);

-- ---------------------------------------------------------------------
-- 7) التقييمات — تقييم واحد بس لكل حجز (unique) وبعد ما الخدمة تخلص
-- ده بيضمن إن التقييمات حقيقية من ناس جت فعلاً
-- ---------------------------------------------------------------------
create table if not exists public.reviews (
  id           uuid primary key default gen_random_uuid(),
  booking_id   uuid not null unique references public.bookings(id) on delete cascade,
  business_id  uuid not null references public.businesses(id) on delete cascade,
  customer_id  uuid not null references public.profiles(id) on delete cascade,
  rating       smallint not null check (rating between 1 and 5),
  comment      text,
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- 8) قائمة الانتظار الذكية (جزء من الميزة الحصرية)
-- العميل بيقول "عايز أي ميعاد يوم كذا" ولو حد لغى، الميعاد بيتعرض عليه أوتوماتيك
-- ---------------------------------------------------------------------
create table if not exists public.waitlist (
  id                 uuid primary key default gen_random_uuid(),
  business_id        uuid not null references public.businesses(id) on delete cascade,
  service_id         uuid not null references public.services(id) on delete cascade,
  -- resource_id فاضي = "أي دكتور/كوافير/ملعب ينفع"
  resource_id        uuid references public.resources(id) on delete cascade,
  customer_id        uuid not null references public.profiles(id) on delete cascade,
  desired_date       date not null,
  -- waiting = مستني، offered = اتعرض عليه ميعاد، accepted = أكده، expired = الوقت خلص، cancelled = خرج من القايمة
  status             text not null default 'waiting'
                     check (status in ('waiting','offered','accepted','expired','cancelled')),
  offer_resource_id  uuid references public.resources(id),
  offer_starts_at    timestamptz,
  offer_ends_at      timestamptz,
  offer_expires_at   timestamptz,
  created_at         timestamptz not null default now()
);

create index if not exists waitlist_lookup_idx
  on public.waitlist (business_id, service_id, desired_date, status, created_at);

-- ---------------------------------------------------------------------
-- 9) الإشعارات داخل التطبيق (بتوصل لايف عن طريق Supabase Realtime)
-- ---------------------------------------------------------------------
create table if not exists public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  kind        text not null default 'info',
  title       text not null,
  body        text not null default '',
  -- payload: بيانات إضافية زي رقم قائمة الانتظار عشان زرار "أكّد الميعاد" يعرف هو إيه
  payload     jsonb not null default '{}'::jsonb,
  read        boolean not null default false,
  created_at  timestamptz not null default now()
);

create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc);
