-- =====================================================================
-- اختبار سيناريو كامل لقاعدة البيانات (اتشغل على Postgres 16 وعدّى)
-- بيجرب: الحجز، منع الحجز المزدوج، قائمة الانتظار، درع الغياب، الإحصائيات، التقييمات
-- لو أي خطوة فشلت، assert بيوقف التيست برسالة واضحة
-- =====================================================================
\set ON_ERROR_STOP 1
begin;

-- مستخدمين تجريبيين: صاحب ملعب + 3 عملاء
insert into auth.users (id, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', '{"full_name":"صاحب الملعب","role":"owner"}'),
  ('00000000-0000-0000-0000-0000000000a1', '{"full_name":"أحمد"}'),
  ('00000000-0000-0000-0000-0000000000b2', '{"full_name":"بسمة"}'),
  ('00000000-0000-0000-0000-0000000000c3', '{"full_name":"كريم"}');

-- ===== صاحب المكان بيعمل ملعب =====
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
insert into businesses (id, owner_id, name, type, base_deposit)
values ('11111111-1111-1111-1111-111111111111', '00000000-0000-0000-0000-00000000000a', 'ملعب النجوم', 'court', 100);
select setup_default_business('11111111-1111-1111-1111-111111111111');
-- سعر ثابت لـ الاختبار عشان حسابات العربون اللى تحت ماتتاثرش بالاسعار الافتراضيه
update services set price = 400 where business_id = '11111111-1111-1111-1111-111111111111';

-- ===== أحمد بيحجز أول ميعاد بكرة =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
create temp table ctx as
select r.id as res, s.id as svc, ((now() at time zone 'Europe/Madrid')::date + 1) as d
from resources r join services s on s.business_id = r.business_id and s.name = 'ساعة ملعب'
where r.business_id = '11111111-1111-1111-1111-111111111111';

do $$
declare c record; n int; first_slot timestamptz; last_slot timestamptz; b bookings;
begin
  select * into c from ctx;
  select count(*), min(starts_at), max(starts_at) into n, first_slot, last_slot
  from get_available_slots(c.res, c.svc, c.d);
  -- من 16:00 لـ 02:00 = 10 ساعات، ساعة ملعب كل نص ساعة → آخر بداية 01:00 → 19 ميعاد
  assert n = 19, 'عدد المواعيد المفروض 19 ولقيت ' || n;
  assert to_char(last_slot at time zone 'Europe/Madrid', 'HH24:MI') = '01:00', 'آخر ميعاد غلط (عبور نص الليل)';

  b := book_slot(c.res, c.svc, first_slot, 'تيست');
  -- عميل جديد = درجة 70 → عربون أساسي 100
  assert b.status = 'pending_deposit' and b.deposit_amount = 100, 'العربون الذكي للعميل الجديد غلط';

  -- محاولة حجز نفس الميعاد تاني لازم تفشل
  begin
    perform book_slot(c.res, c.svc, first_slot, null);
    assert false, 'الحجز المزدوج عدّى!';
  exception when raise_exception then
    assert sqlerrm = 'SLOT_TAKEN', 'رسالة غلط: ' || sqlerrm;
  end;

  -- ميعاد 16:30 متداخل مع 16:00-17:00 فلازم يختفي من المتاح
  assert not exists (select 1 from get_available_slots(c.res, c.svc, c.d) where starts_at = first_slot + interval '30 minutes'),
    'ميعاد متداخل لسه ظاهر';
  -- ميعاد 17:00 لازم يفضل متاح (الفترة [) مش بتتداخل)
  assert exists (select 1 from get_available_slots(c.res, c.svc, c.d) where starts_at = first_slot + interval '60 minutes'),
    'ميعاد 17:00 اختفى غلط';
end $$;

-- ===== بسمة بتدخل قائمة الانتظار لنفس اليوم =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000b2';
insert into waitlist (business_id, service_id, customer_id, desired_date)
select '11111111-1111-1111-1111-111111111111', svc, '00000000-0000-0000-0000-0000000000b2', d from ctx;

-- ===== أحمد بيلغي → الميعاد يتعرض على بسمة أوتوماتيك =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
select cancel_booking((select id from bookings where customer_id = '00000000-0000-0000-0000-0000000000a1'));

-- ===== كريم مايشوفش الميعاد المحجوز مؤقتاً لبسمة =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000c3';
do $$
declare c record; w_start timestamptz;
begin
  select * into c from ctx;
  reset role;  -- نقرا الـ waitlist كأدمن
  select offer_starts_at into w_start from waitlist where customer_id = '00000000-0000-0000-0000-0000000000b2' and status = 'offered';
  assert w_start is not null, 'العرض ماوصلش لقائمة الانتظار';
  set local role authenticated;
  assert not exists (select 1 from get_available_slots(c.res, c.svc, c.d) where starts_at = w_start),
    'الميعاد المعروض على قائمة الانتظار ظاهر لعميل تاني';
end $$;

-- ===== بسمة بتأكد العرض =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000b2';
do $$
declare b bookings; nid uuid;
begin
  select (payload->>'waitlist_id')::uuid into nid from notifications where kind = 'waitlist_offer' limit 1;
  assert nid is not null, 'إشعار العرض مش ظاهر لبسمة';
  b := accept_waitlist_offer(nid);
  assert b.source = 'waitlist', 'مصدر الحجز المفروض waitlist';
end $$;

-- ===== درع الغياب: كريم ماجاش مرتين قبل كده → درجته تقل والعربون يزيد =====
reset role;
insert into bookings (business_id, resource_id, service_id, customer_id, starts_at, ends_at, status, price)
select '11111111-1111-1111-1111-111111111111', res, svc, '00000000-0000-0000-0000-0000000000c3',
       now() - (g || ' days')::interval, now() - (g || ' days')::interval + interval '1 hour', 'no_show', 400
from ctx, generate_series(2, 3) g;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000c3';
do $$
declare p jsonb;
begin
  p := preview_deposit('11111111-1111-1111-1111-111111111111', 400);
  -- 70 - 2×25 = 20 → أقل من 50 → نص السعر = 200
  assert (p->>'score')::int = 20, 'درجة كريم غلط: ' || (p->>'score');
  assert (p->>'deposit')::numeric = 200, 'عربون كريم غلط: ' || (p->>'deposit');
  -- كريم مايقدرش يقيّم حجز ماخلصش
  begin
    insert into reviews (booking_id, business_id, customer_id, rating)
    select id, business_id, customer_id, 5 from bookings where customer_id = '00000000-0000-0000-0000-0000000000c3' limit 1;
    assert false, 'تقييم على حجز ماخلصش عدّى!';
  exception when insufficient_privilege then null;  -- مرفوض من RLS ✅
  end;
end $$;

-- ===== صاحب المكان: الإحصائيات =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
do $$
declare s jsonb;
begin
  s := business_stats('11111111-1111-1111-1111-111111111111', current_date - 30, current_date + 30);
  assert (s->>'no_show')::int = 2, 'عدد الغياب في الإحصائيات غلط';
  assert (s->>'saved_by_waitlist')::int = 1, 'المواعيد المنقذة غلط';
  raise notice 'الإحصائيات: %', s;
end $$;

-- ===== عميل مايقدرش يشوف إحصائيات مكان مش بتاعه =====
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
do $$
begin
  perform business_stats('11111111-1111-1111-1111-111111111111', current_date, current_date);
  assert false, 'عميل شاف إحصائيات صاحب المكان!';
exception when raise_exception then
  assert sqlerrm = 'FORBIDDEN';
end $$;

-- ===== مهمة الانتهاء الدورية بتشتغل من غير أخطاء =====
reset role;
select expire_jobs();

\echo '✅ كل اختبارات قاعدة البيانات عدّت'
rollback;
