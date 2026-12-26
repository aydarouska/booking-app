-- هو ملف لاضافه المحتوى الانجليزى و هو خاص بـ عرض اسماء الاماكن و الخدمات باللغتين
-- كل عمود _en اختيارى، يعنى مثلا لو صاحب المكان ماكتبش اسم انجليزى التطبيق بيعرض الاسم الاصلى

-- اضافه الاعمده الانجليزى وده بيتم عن طريق ال alter table
alter table public.businesses
  add column if not exists name_en                 text,
  add column if not exists city_en                 text,
  add column if not exists address_en              text,
  add column if not exists deposit_instructions_en text;
alter table public.services  add column if not exists name_en text;
alter table public.resources add column if not exists name_en text;
alter table public.profiles  add column if not exists full_name_en text;

-- هذا يقوم بـ ترجمه الخدمات الافتراضيه اللى اتعملت قبل كده من setup_default_business
update public.services s set name_en = t.en
from (values
  ('كشف', 'Check-up'),
  ('استشارة', 'Consultation'),
  ('قص شعر', 'Haircut'),
  ('صبغة', 'Hair coloring'),
  ('سشوار', 'Blow-dry'),
  ('ساعة ملعب', '1-hour pitch'),
  ('ساعة ونص', '90-minute pitch')
) as t(ar, en)
where s.name = t.ar and s.name_en is null;

update public.resources r set name_en = t.en
from (values
  ('الدكتور', 'Doctor'),
  ('الكوافير 1', 'Stylist 1'),
  ('ملعب 1', 'Pitch 1')
) as t(ar, en)
where r.name = t.ar and r.name_en is null;

-- تم تعديلها عشان ال payload يشيل اسم الخدمه باللغتين و الميعاد، و التطبيق يكتب الاشعار بلغه المستخدم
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
      'starts_at', p_starts_at
    )
  );

  return v_booking;
end;
$$;

-- تم اضافه starts_at فى ال payload لنفس السبب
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
    jsonb_build_object('waitlist_id', w.id, 'starts_at', p_starts)
  );
end;
$$;

-- تم اضافه name_en لـ جدول الاكثر طلبا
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
      select coalesce(jsonb_agg(jsonb_build_object('name', s.name, 'name_en', s.name_en, 'count', z.c) order by z.c desc), '[]'::jsonb)
      from (select service_id, count(*) c from b where status <> 'cancelled' group by 1) z
      join services s on s.id = z.service_id
    )
  ) into v
  from b;

  return v;
end;
$$;

-- تم اضافه الاسماء الانجليزى لـ الخدمات و الموارد الافتراضيه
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
  values (
    p_business,
    case v_b.type when 'clinic' then 'الدكتور' when 'salon' then 'الكوافير 1' else 'ملعب 1' end,
    case v_b.type when 'clinic' then 'Doctor' when 'salon' then 'Stylist 1' else 'Pitch 1' end
  )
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
    insert into services (business_id, name, name_en, duration_minutes, price) values
      (p_business, 'كشف', 'Check-up', 30, 300), (p_business, 'استشارة', 'Consultation', 15, 150);
  elsif v_b.type = 'salon' then
    insert into services (business_id, name, name_en, duration_minutes, price) values
      (p_business, 'قص شعر', 'Haircut', 30, 120), (p_business, 'صبغة', 'Hair coloring', 90, 450), (p_business, 'سشوار', 'Blow-dry', 30, 100);
  else
    insert into services (business_id, name, name_en, duration_minutes, price) values
      (p_business, 'ساعة ملعب', '1-hour pitch', 60, 400), (p_business, 'ساعة ونص', '90-minute pitch', 90, 550);
  end if;
end;
$$;
