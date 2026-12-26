-- =====================================================================
-- 0007: عمله و توقيت لكل مكان، و نوعين جداد (سبا و لياقه)
-- =====================================================================

-- كل مكان بقى له عمله، يعنى مثلا EUR لـ اماكن اسبانيا و EGP لـ اماكن مصر
alter table public.businesses
  add column if not exists currency text not null default 'EUR' check (currency ~ '^[A-Z]{3}$');
alter table public.businesses alter column timezone set default 'Europe/Madrid';

alter table public.businesses drop constraint if exists businesses_type_check;
alter table public.businesses
  add constraint businesses_type_check check (type in ('clinic', 'salon', 'court', 'spa', 'gym'));

-- تم اضافه timezone فى ال payload عشان الاشعار يعرض الميعاد بتوقيت المكان مش بتوقيت الموبايل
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
    jsonb_build_object(
      'booking_id', v_booking.id,
      'service', v_service.name,
      'service_en', v_service.name_en,
      'starts_at', p_starts_at,
      'timezone', v_business.timezone
    )
  );

  return v_booking;
end;
$$;

-- تم اضافه timezone فى ال payload لنفس السبب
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
    jsonb_build_object('waitlist_id', w.id, 'starts_at', p_starts, 'timezone', v_tz)
  );
end;
$$;

-- تم تعديلها عشان يوم الانتظار ينتهى بتوقيت المكان نفسه، لانها كانت بتوقيت القاهره لكل الاماكن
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
  update waitlist w set status = 'expired'
  from businesses b
  where b.id = w.business_id and w.status = 'waiting' and w.desired_date < (now() at time zone b.timezone)::date;
end;
$$;

-- تم تعديلها عشان النوعين الجداد و الاسعار باليورو
create or replace function public.setup_default_business(p_business uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_b   businesses;
  v_res uuid;
  d     int;
begin
  select * into v_b from businesses where id = p_business and owner_id = auth.uid();
  if not found then raise exception 'FORBIDDEN'; end if;

  insert into resources (business_id, name, name_en)
  select p_business, t.ar, t.en
  from (values
    ('clinic', 'الدكتور', 'Doctor'),
    ('salon', 'الكوافير 1', 'Stylist 1'),
    ('court', 'ملعب 1', 'Pitch 1'),
    ('spa', 'غرفة 1', 'Room 1'),
    ('gym', 'المدرب 1', 'Trainer 1')
  ) as t(type, ar, en)
  where t.type = v_b.type
  returning id into v_res;

  for d in 0..6 loop
    if v_b.type = 'court' then
      -- الملاعب كل يوم من 4 العصر لـ 2 الفجر (مثال على الشغل اللي بيعدّي نص الليل)
      insert into working_hours (resource_id, weekday, start_time, end_time) values (v_res, d, '16:00', '02:00');
    elsif d <> 0 then
      -- باقى الانواع: كل الايام ما عدا الاحد (0) من 10 الصبح لـ 8 بالليل
      insert into working_hours (resource_id, weekday, start_time, end_time) values (v_res, d, '10:00', '20:00');
    end if;
  end loop;

  insert into services (business_id, name, name_en, duration_minutes, price)
  select p_business, t.ar, t.en, t.mins, t.price
  from (values
    ('clinic', 'كشف', 'Check-up', 30, 45),
    ('clinic', 'استشارة', 'Consultation', 15, 25),
    ('salon', 'قص شعر', 'Haircut', 30, 35),
    ('salon', 'صبغة', 'Hair coloring', 90, 85),
    ('salon', 'سشوار', 'Blow-dry', 30, 22),
    ('court', 'ساعة ملعب', '1-hour pitch', 60, 45),
    ('court', 'ساعة ونص', '90-minute pitch', 90, 60),
    ('spa', 'مساج استرخاء', 'Relaxing massage', 60, 60),
    ('spa', 'جلسة حمّام', 'Hammam session', 90, 39),
    ('gym', 'تدريب شخصي', 'Personal training', 60, 40),
    ('gym', 'حصة يوجا', 'Yoga class', 60, 15)
  ) as t(type, ar, en, mins, price)
  where t.type = v_b.type;
end;
$$;
