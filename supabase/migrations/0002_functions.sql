-- =====================================================================
-- حجزي (Hagzy) — الملف 2: الدوال (المنطق كله هنا على السيرفر)
-- ليه المنطق في قاعدة البيانات مش في التطبيق؟
-- عشان محدش يقدر يتلاعب بالتطبيق ويحجز ميعاد محجوز أو يتهرب من العربون
-- =====================================================================

-- ---------------------------------------------------------------------
-- عمل profile أوتوماتيك أول ما حد يعمل حساب
-- البيانات (الاسم/الموبايل/النوع) بتيجي من signUp(data: {...}) في التطبيق
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, phone, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    new.raw_user_meta_data->>'phone',
    -- لو التطبيق بعت role غريب، نخليه customer عشان الأمان
    case when new.raw_user_meta_data->>'role' = 'owner' then 'owner' else 'customer' end
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- =====================================================================
-- ⭐ الميزة الحصرية "درع الغياب" — الجزء 1: درجة التزام العميل (0 → 100)
-- =====================================================================
-- الفكرة: أكبر وجع لأصحاب العيادات والصالونات والملاعب هو العميل اللي يحجز ومايجيش.
-- الحل المعتاد في السوق: عربون ثابت على الكل → وده بيطفّش العملاء الملتزمين.
-- حلنا: كل عميل له درجة التزام محسوبة من آخر 20 حجز ليه في كل الأماكن:
--   - بنبدأ من 70 (عميل جديد = محايد)
--   - كل حجز خلص (completed) = +2 (لحد 15 حجز بس عشان مايوصلش لأرقام مبالغ فيها)
--   - كل مرة ماجاش (no_show) = -25  (أكبر عقوبة لأنها أكبر خسارة لصاحب المكان)
--   - كل إلغاء متأخر (أقل من 3 ساعات قبل الميعاد ومن العميل نفسه) = -10
--   - النتيجة بتتحبس بين 0 و 100
-- نفس المعادلة دي مكتوبة في Dart في lib/domain/reliability.dart وعليها تيستات
-- ---------------------------------------------------------------------
create or replace function public.customer_reliability(p_customer uuid)
returns int language sql stable security definer set search_path = public as $$
  with recent as (
    select status, starts_at, cancelled_at, cancelled_by, customer_id
    from bookings
    where customer_id = p_customer
      and (
        status in ('completed','no_show')
        -- الإلغاء بيتحسب بس لو العميل هو اللي لغى (مش صاحب المكان ولا السيستم)
        or (status = 'cancelled' and cancelled_by = p_customer)
      )
    order by starts_at desc
    limit 20
  ),
  agg as (
    select
      count(*) filter (where status = 'completed')                          as done,
      count(*) filter (where status = 'no_show')                            as no_show,
      -- starts_at - cancelled_at = الوقت اللي كان فاضل على الميعاد لحظة الإلغاء
      count(*) filter (where status = 'cancelled'
                         and starts_at - cancelled_at < interval '3 hours') as late_cancel,
      count(*)                                                              as total
    from recent
  )
  select case
    when total = 0 then 70
    -- greatest(0, least(100, x)) = "احبس x بين 0 و 100"
    else greatest(0, least(100, 70 + least(done, 15) * 2 - no_show * 25 - late_cancel * 10))
  end::int
  from agg;
$$;

-- =====================================================================
-- ⭐ درع الغياب — الجزء 2: العربون الذكي
-- =====================================================================
--   درجة 80 أو أكتر  → مفيش عربون (مكافأة للعميل الملتزم)
--   من 50 لـ 79      → العربون الأساسي اللي حاطه صاحب المكان
--   أقل من 50        → نص سعر الخدمة (أو العربون الأساسي لو أكبر)
-- least(..., p_price) في كل الحالات = العربون عمره ما يزيد عن سعر الخدمة نفسها
-- ---------------------------------------------------------------------
create or replace function public.deposit_for(p_policy text, p_score int, p_base numeric, p_price numeric)
returns numeric language sql immutable as $$
  select case
    when p_policy = 'off'    then 0
    when p_policy = 'always' then least(p_base, p_price)
    when p_score >= 80       then 0
    when p_score >= 50       then least(p_base, p_price)
    else least(p_price, greatest(p_base, round(p_price * 0.5)))
  end;
$$;

-- التطبيق بينادي دي قبل تأكيد الحجز عشان يوري العميل "درجتك كذا والعربون كذا"
create or replace function public.preview_deposit(p_business uuid, p_price numeric)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_score int := public.customer_reliability(auth.uid());
  v_b businesses;
begin
  select * into v_b from businesses where id = p_business;
  if not found then raise exception 'NOT_FOUND'; end if;
  return jsonb_build_object(
    'score', v_score,
    'deposit', public.deposit_for(v_b.deposit_policy, v_score, v_b.base_deposit, p_price),
    'instructions', v_b.deposit_instructions
  );
end;
$$;

-- =====================================================================
-- المواعيد المتاحة لمورد معين في يوم معين
-- =====================================================================
create or replace function public.get_available_slots(p_resource uuid, p_service uuid, p_date date)
returns table (starts_at timestamptz, ends_at timestamptz)
language sql stable security definer set search_path = public as $$
  with ctx as (
    select b.timezone, b.slot_minutes, s.duration_minutes
    from resources r
    join businesses b on b.id = r.business_id
    join services   s on s.id = p_service and s.business_id = b.id
    where r.id = p_resource and r.active and s.active
  ),
  windows as (
    select
      -- (p_date + start_time) بيدينا timestamp من غير توقيت زي "2026-12-06 10:00"
      -- at time zone 'Africa/Cairo' بتقول: "الوقت ده بتوقيت القاهرة" وبتحوله لـ timestamptz صح
      ((p_date + wh.start_time) at time zone ctx.timezone) as win_start,
      -- لو وقت النهاية أصغر من البداية (ملعب لحد 2 الفجر) يبقى النهاية في اليوم اللي بعده: p_date + 1
      (((case when wh.end_time <= wh.start_time then p_date + 1 else p_date end) + wh.end_time)
        at time zone ctx.timezone) as win_end,
      ctx.slot_minutes,
      ctx.duration_minutes
    from working_hours wh, ctx
    -- extract(dow) بيرجع 0 للأحد ... 6 للسبت، نفس ترقيم عمود weekday
    where wh.resource_id = p_resource and wh.weekday = extract(dow from p_date)::int
  ),
  candidates as (
    select
      gs as starts_at,
      gs + make_interval(mins => w.duration_minutes) as ends_at
    from windows w,
    -- generate_series بتولد مواعيد: من بداية الشغل، لحد (النهاية - مدة الخدمة)، كل slot_minutes
    -- ليه (النهاية - مدة الخدمة)؟ عشان خدمة مدتها ساعة ماينفعش تبدأ قبل القفل بنص ساعة
    generate_series(
      w.win_start,
      w.win_end - make_interval(mins => w.duration_minutes),
      make_interval(mins => w.slot_minutes)
    ) gs
  )
  select c.starts_at, c.ends_at
  from candidates c
  where c.starts_at > now()
    -- مش متداخل مع حجز شغال
    and not exists (
      select 1 from bookings bk
      where bk.resource_id = p_resource
        and bk.status in ('pending_deposit','confirmed')
        and tstzrange(bk.starts_at, bk.ends_at, '[)') && tstzrange(c.starts_at, c.ends_at, '[)')
    )
    -- مش محجوز مؤقتاً لعميل في قائمة الانتظار (معروض عليه وفاضل له وقت يأكد)
    -- إلا لو أنا نفسي العميل ده — عشان أقدر أأكده
    and not exists (
      select 1 from waitlist wl
      where wl.offer_resource_id = p_resource
        and wl.status = 'offered'
        and wl.offer_expires_at > now()
        and wl.customer_id is distinct from auth.uid()
        and wl.offer_starts_at < c.ends_at and wl.offer_ends_at > c.starts_at
    )
  order by c.starts_at;
$$;

-- =====================================================================
-- الدالة الداخلية اللي بتعمل الحجز فعلاً (مش متاحة للتطبيق مباشرة — شوف REVOKE تحت)
-- =====================================================================
create or replace function public._create_booking(
  p_customer uuid, p_resource uuid, p_service uuid, p_starts_at timestamptz,
  p_notes text, p_source text
)
returns public.bookings language plpgsql security definer set search_path = public as $$
declare
  v_service  services;
  v_business businesses;
  v_local    date;
  v_score    int;
  v_deposit  numeric;
  v_booking  bookings;
begin
  if p_customer is null then raise exception 'NOT_AUTHENTICATED'; end if;

  -- نتأكد إن الخدمة والمورد تبع نفس المكان وشغالين
  select s.* into v_service
  from services s join resources r on r.business_id = s.business_id
  where s.id = p_service and r.id = p_resource and s.active and r.active;
  if not found then raise exception 'INVALID_SERVICE'; end if;

  select * into v_business from businesses where id = v_service.business_id;
  if p_starts_at <= now() then raise exception 'SLOT_IN_PAST'; end if;

  -- اليوم المحلي للميعاد (بتوقيت المكان)
  v_local := (p_starts_at at time zone v_business.timezone)::date;

  -- لازم الميعاد يكون واحد من المواعيد المعروضة فعلاً (مش وقت عشوائي زي 10:07)
  -- بنشيك على اليوم واليوم اللي قبله عشان مواعيد بعد نص الليل (جاية من شغل اليوم اللي فات)
  if not exists (
    select 1 from public.get_available_slots(p_resource, p_service, v_local) sl where sl.starts_at = p_starts_at
    union all
    select 1 from public.get_available_slots(p_resource, p_service, v_local - 1) sl where sl.starts_at = p_starts_at
  ) then
    raise exception 'SLOT_TAKEN';
  end if;

  v_score   := public.customer_reliability(p_customer);
  v_deposit := public.deposit_for(v_business.deposit_policy, v_score, v_business.base_deposit, v_service.price);

  begin
    insert into bookings (business_id, resource_id, service_id, customer_id, starts_at, ends_at,
                          status, price, deposit_amount, source, notes)
    values (
      v_business.id, p_resource, p_service, p_customer, p_starts_at,
      p_starts_at + make_interval(mins => v_service.duration_minutes),
      -- لو فيه عربون → الحجز يستنى الدفع، لو مفيش → مؤكد على طول
      case when v_deposit > 0 then 'pending_deposit' else 'confirmed' end,
      v_service.price, v_deposit, p_source, p_notes
    )
    returning * into v_booking;
  exception when exclusion_violation then
    -- ⚠️ هنا الحماية الحقيقية: لو اتنين عدّوا من الفحص اللي فوق في نفس اللحظة،
    -- قيد bookings_no_overlap بيرفض التاني، فإحنا بنحول الخطأ لرسالة مفهومة
    raise exception 'SLOT_TAKEN';
  end;

  -- إشعار لصاحب المكان إن فيه حجز جديد
  insert into notifications (user_id, kind, title, body, payload)
  values (
    v_business.owner_id, 'new_booking', 'حجز جديد 📅',
    v_service.name || ' — ' || to_char(p_starts_at at time zone v_business.timezone, 'YYYY-MM-DD HH24:MI'),
    jsonb_build_object('booking_id', v_booking.id)
  );

  return v_booking;
end;
$$;

-- الدالة اللي التطبيق بيناديها: بتاخد هوية العميل من التوكن (auth.uid()) مش من الباراميترز
-- كده محدش يقدر يحجز باسم حد تاني
create or replace function public.book_slot(
  p_resource uuid, p_service uuid, p_starts_at timestamptz, p_notes text default null
)
returns public.bookings language sql security definer set search_path = public as $$
  select * from public._create_booking(auth.uid(), p_resource, p_service, p_starts_at, p_notes, 'app');
$$;

-- =====================================================================
-- إلغاء حجز (العميل أو صاحب المكان)
-- =====================================================================
create or replace function public.cancel_booking(p_booking uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v bookings;
begin
  -- for update = نقفل الصف ده لحد ما نخلص عشان مايحصلش إلغاء مرتين في نفس الوقت
  select * into v from bookings where id = p_booking for update;
  if not found then raise exception 'NOT_FOUND'; end if;
  if v.customer_id <> auth.uid()
     and not exists (select 1 from businesses where id = v.business_id and owner_id = auth.uid()) then
    raise exception 'FORBIDDEN';
  end if;
  if v.status not in ('pending_deposit','confirmed') then raise exception 'NOT_CANCELLABLE'; end if;

  update bookings set status = 'cancelled', cancelled_at = now(), cancelled_by = auth.uid()
  where id = p_booking;
  -- التريجر on_booking_cancelled (تحت) هيعرض الميعاد على قائمة الانتظار لوحده
end;
$$;

-- =====================================================================
-- ⭐ درع الغياب — الجزء 3: إنقاذ الميعاد الملغي من قائمة الانتظار
-- =====================================================================
create or replace function public.offer_slot_to_waitlist(
  p_business uuid, p_service uuid, p_resource uuid, p_starts timestamptz, p_ends timestamptz
)
returns void language plpgsql security definer set search_path = public as $$
declare
  w    waitlist;
  v_tz text;
begin
  select timezone into v_tz from businesses where id = p_business;

  -- أول واحد في الطابور (الأقدم) لنفس الخدمة ونفس اليوم
  select * into w from waitlist
  where business_id = p_business
    and service_id  = p_service
    and status      = 'waiting'
    and desired_date = (p_starts at time zone v_tz)::date
    and (resource_id is null or resource_id = p_resource)
  order by created_at
  limit 1
  -- skip locked: لو صف متقفل من عملية تانية بنعدّيه بدل ما نستنى (أسرع ومفيش تعليق)
  for update skip locked;

  if not found then return; end if;

  update waitlist set
    status            = 'offered',
    offer_resource_id = p_resource,
    offer_starts_at   = p_starts,
    offer_ends_at     = p_ends,
    -- العميل معاه 15 دقيقة يأكد، بعدها الميعاد بيروح للي بعده (expire_jobs)
    offer_expires_at  = now() + interval '15 minutes'
  where id = w.id;

  insert into notifications (user_id, kind, title, body, payload)
  values (
    w.customer_id, 'waitlist_offer', 'فيه ميعاد فضي ليك! ⏰',
    'ميعاد الساعة ' || to_char(p_starts at time zone v_tz, 'HH24:MI')
      || ' بقى متاح. أكّده خلال 15 دقيقة قبل ما يروح للي بعدك.',
    jsonb_build_object('waitlist_id', w.id)
  );
end;
$$;

-- تريجر: أول ما حجز يتلغي → اعرضه على قائمة الانتظار
create or replace function public.on_booking_cancelled()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'cancelled'
     and old.status in ('pending_deposit','confirmed')
     -- لو الميعاد فاضل عليه أقل من 20 دقيقة مفيش فايدة نعرضه، محدش هيلحق
     and new.starts_at > now() + interval '20 minutes' then
    perform public.offer_slot_to_waitlist(new.business_id, new.service_id, new.resource_id, new.starts_at, new.ends_at);
  end if;
  return new;
end;
$$;

drop trigger if exists booking_cancelled_trg on public.bookings;
create trigger booking_cancelled_trg
  after update of status on public.bookings
  for each row execute function public.on_booking_cancelled();

-- العميل بيأكد الميعاد اللي اتعرض عليه
create or replace function public.accept_waitlist_offer(p_waitlist uuid)
returns public.bookings language plpgsql security definer set search_path = public as $$
declare
  w waitlist;
  v_booking bookings;
begin
  select * into w from waitlist where id = p_waitlist and customer_id = auth.uid() for update;
  if not found then raise exception 'NOT_FOUND'; end if;
  if w.status <> 'offered' or w.offer_expires_at < now() then raise exception 'OFFER_EXPIRED'; end if;

  v_booking := public._create_booking(auth.uid(), w.offer_resource_id, w.service_id, w.offer_starts_at, null, 'waitlist');
  update waitlist set status = 'accepted' where id = w.id;
  return v_booking;
end;
$$;

-- =====================================================================
-- مهام دورية (كل دقيقة عن طريق pg_cron — شوف ملف 0004)
-- =====================================================================
create or replace function public.expire_jobs()
returns void language plpgsql security definer set search_path = public as $$
declare r record;
begin
  -- 1) حجوزات العربون اللي مااتدفعتش خلال 30 دقيقة تتلغي
  --    cancelled_by = null عشان مانحسبهاش "إلغاء متأخر" على العميل
  --    والتريجر هيعرض الميعاد على قائمة الانتظار لوحده
  update bookings set status = 'cancelled', cancelled_at = now(), cancelled_by = null
  where status = 'pending_deposit' and created_at < now() - interval '30 minutes';

  -- 2) عروض قائمة الانتظار اللي وقتها خلص → تنتهي، والميعاد يروح للي بعده
  for r in
    update waitlist set status = 'expired'
    where status = 'offered' and offer_expires_at < now()
    returning business_id, service_id, offer_resource_id, offer_starts_at, offer_ends_at
  loop
    if r.offer_starts_at > now() + interval '20 minutes' then
      perform public.offer_slot_to_waitlist(r.business_id, r.service_id, r.offer_resource_id, r.offer_starts_at, r.offer_ends_at);
    end if;
  end loop;

  -- 3) قوائم انتظار أيام عدّت → تتقفل
  update waitlist set status = 'expired'
  where status = 'waiting' and desired_date < (now() at time zone 'Africa/Cairo')::date;
end;
$$;

-- =====================================================================
-- أوامر صاحب المكان
-- =====================================================================
create or replace function public.owner_set_status(p_booking uuid, p_status text)
returns void language plpgsql security definer set search_path = public as $$
declare v bookings;
begin
  if p_status not in ('completed','no_show') then raise exception 'INVALID_STATUS'; end if;
  select bk.* into v from bookings bk join businesses b on b.id = bk.business_id
  where bk.id = p_booking and b.owner_id = auth.uid() for update of bk;
  if not found then raise exception 'FORBIDDEN'; end if;
  if v.status not in ('confirmed','pending_deposit') then raise exception 'NOT_ALLOWED'; end if;
  -- ماينفعش تقول "ماجاش" قبل ما ميعاده ييجي أصلاً
  if v.starts_at > now() then raise exception 'TOO_EARLY'; end if;
  update bookings set status = p_status where id = p_booking;
end;
$$;

create or replace function public.confirm_deposit(p_booking uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update bookings bk set status = 'confirmed', deposit_paid = true
  from businesses b
  where bk.id = p_booking and b.id = bk.business_id and b.owner_id = auth.uid()
    and bk.status = 'pending_deposit';
  if not found then raise exception 'NOT_ALLOWED'; end if;
end;
$$;

-- =====================================================================
-- إحصائيات لوحة التحكم (كلها في استعلام واحد بيرجع JSON)
-- =====================================================================
create or replace function public.business_stats(p_business uuid, p_from date, p_to date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_tz text;
  v    jsonb;
begin
  select timezone into v_tz from businesses where id = p_business and owner_id = auth.uid();
  if not found then raise exception 'FORBIDDEN'; end if;

  with b as (
    select bk.*, (bk.starts_at at time zone v_tz) as local_start
    from bookings bk
    where bk.business_id = p_business
      and (bk.starts_at at time zone v_tz)::date between p_from and p_to
  )
  select jsonb_build_object(
    'total',      count(*),
    'completed',  count(*) filter (where status = 'completed'),
    'no_show',    count(*) filter (where status = 'no_show'),
    'cancelled',  count(*) filter (where status = 'cancelled'),
    'revenue',    coalesce(sum(price) filter (where status = 'completed'), 0),
    -- المواعيد اللي كانت هتضيع واتنقذت من قائمة الانتظار — رقم بيبيع الميزة لصاحب المكان
    'saved_by_waitlist', count(*) filter (where source = 'waitlist' and status <> 'cancelled'),
    'saved_revenue', coalesce(sum(price) filter (where source = 'waitlist' and status = 'completed'), 0),
    'daily', (
      select coalesce(jsonb_agg(jsonb_build_object('day', d, 'count', c) order by d), '[]'::jsonb)
      from (select local_start::date d, count(*) c from b where status <> 'cancelled' group by 1) x
    ),
    'peak_hours', (
      select coalesce(jsonb_agg(jsonb_build_object('hour', h, 'count', c) order by h), '[]'::jsonb)
      from (select extract(hour from local_start)::int h, count(*) c from b where status <> 'cancelled' group by 1) y
    ),
    'by_service', (
      select coalesce(jsonb_agg(jsonb_build_object('name', s.name, 'count', z.c) order by z.c desc), '[]'::jsonb)
      from (select service_id, count(*) c from b where status <> 'cancelled' group by 1) z
      join services s on s.id = z.service_id
    )
  ) into v
  from b;

  return v;
end;
$$;

-- =====================================================================
-- إعداد مكان جديد بقيم افتراضية (مورد + مواعيد عمل + خدمات حسب النوع)
-- بيوفر على صاحب المكان إنه يدخل كل حاجة من الصفر
-- =====================================================================
create or replace function public.setup_default_business(p_business uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_b   businesses;
  v_res uuid;
  d     int;
begin
  select * into v_b from businesses where id = p_business and owner_id = auth.uid();
  if not found then raise exception 'FORBIDDEN'; end if;

  insert into resources (business_id, name)
  values (p_business, case v_b.type when 'clinic' then 'الدكتور' when 'salon' then 'الكوافير 1' else 'ملعب 1' end)
  returning id into v_res;

  for d in 0..6 loop
    if v_b.type = 'court' then
      -- الملاعب كل يوم من 4 العصر لـ 2 الفجر (مثال على الشغل اللي بيعدّي نص الليل)
      insert into working_hours (resource_id, weekday, start_time, end_time) values (v_res, d, '16:00', '02:00');
    elsif d <> 5 then
      -- العيادات والصالونات: كل الأيام ما عدا الجمعة (5) من 10 الصبح لـ 10 بالليل
      insert into working_hours (resource_id, weekday, start_time, end_time) values (v_res, d, '10:00', '22:00');
    end if;
  end loop;

  if v_b.type = 'clinic' then
    insert into services (business_id, name, duration_minutes, price) values
      (p_business, 'كشف', 30, 300), (p_business, 'استشارة', 15, 150);
  elsif v_b.type = 'salon' then
    insert into services (business_id, name, duration_minutes, price) values
      (p_business, 'قص شعر', 30, 120), (p_business, 'صبغة', 90, 450), (p_business, 'سشوار', 30, 100);
  else
    insert into services (business_id, name, duration_minutes, price) values
      (p_business, 'ساعة ملعب', 60, 400), (p_business, 'ساعة ونص', 90, 550);
  end if;
end;
$$;

-- =====================================================================
-- تحديث متوسط التقييم أوتوماتيك بعد كل تقييم جديد
-- =====================================================================
create or replace function public.on_review_inserted()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update businesses b set
    rating_count = s.cnt,
    rating_avg   = round(s.avg_rating, 2)
  from (select count(*) cnt, avg(rating) avg_rating from reviews where business_id = new.business_id) s
  where b.id = new.business_id;
  return new;
end;
$$;

drop trigger if exists review_inserted_trg on public.reviews;
create trigger review_inserted_trg
  after insert on public.reviews
  for each row execute function public.on_review_inserted();

-- =====================================================================
-- 🔐 الدوال الداخلية ممنوع التطبيق يناديها مباشرة
-- (Supabase بيدي صلاحية تنفيذ لأي دالة جديدة في public افتراضياً)
-- =====================================================================
revoke execute on function public._create_booking(uuid, uuid, uuid, timestamptz, text, text) from public, anon, authenticated;
revoke execute on function public.offer_slot_to_waitlist(uuid, uuid, uuid, timestamptz, timestamptz) from public, anon, authenticated;
revoke execute on function public.expire_jobs() from public, anon, authenticated;
revoke execute on function public.customer_reliability(uuid) from public, anon, authenticated;
