-- =====================================================================
-- هو ملف لـ بيانات التجربه: 10 اماكن فى مدريد، و كلها اماكن وهميه لـ العرض بس
-- لازم يكون فيه حساب owner@demo.app من نوع owner قبل ما تشغله
-- ينفع يتشغل اكتر من مره وده بيتم عن طريق ال on conflict و ال not exists
-- ارقام التليفون بتبدا بـ 000 عشان ماتبقاش رقم حد حقيقى
-- =====================================================================

insert into public.businesses (
  id, owner_id, type, name, name_en, address, address_en, city, city_en, phone, image_url,
  slot_minutes, base_deposit, deposit_instructions, deposit_instructions_en, timezone, currency, created_at
)
select t.id::uuid, u.id, t.type, t.name, t.name_en, t.address, t.address_en, 'مدريد', 'Madrid', t.phone, t.image_url,
  t.slot, t.deposit, 'Bizum على ' || t.phone, 'Bizum to ' || t.phone, 'Europe/Madrid', 'EUR',
  -- الترتيب فى شاشه الاستكشاف بيمشى على created_at لما التقييمات تتساوى
  timestamptz '2026-12-01 10:00+00' + make_interval(mins => t.sort)
from (values
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'clinic', 'عيادة ريتيرو للأسنان', 'Retiro Smile Dental Clinic', 'شارع ألكالا، ريتيرو', 'Calle de Alcalá, Retiro', '+34 000 000 001', 'https://images.unsplash.com/photo-1629909613654-28e377c37b09?w=1000&h=660&fit=crop&q=75', 30, 20, 1),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'salon', 'الكوافير المغربي', 'Moroccan Coiffure', 'شارع إمباخادوريس، لافابيس', 'Calle de Embajadores, Lavapiés', '+34 000 000 002', 'https://images.unsplash.com/photo-1633681926022-84c23e8cb2d6?w=1000&h=660&fit=crop&q=75', 30, 10, 3),
  ('d0d0d0d0-0000-4000-8000-0000000000c3', 'court', 'ملاعب فاييكاس لكرة القدم', 'Vallecas Football Pitches', 'شارع ألبوفيرا، فاييكاس', 'Avenida de la Albufera, Vallecas', '+34 000 000 003', 'https://images.unsplash.com/photo-1574629810360-7efbbe195018?w=1000&h=660&fit=crop&q=75', 30, 15, 10),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'clinic', 'مستشفى مدريد', 'Madrid Hospital', 'باسيو دي لا كاستيانا، تشامارتين', 'Paseo de la Castellana, Chamartín', '+34 000 000 004', 'https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?w=1000&h=660&fit=crop&q=75', 30, 25, 2),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'clinic', 'مستشفى ليفانتي', 'Levante Hospital', 'شارع أرتورو سوريا، سيوداد لينيال', 'Calle de Arturo Soria, Ciudad Lineal', '+34 000 000 005', 'https://images.unsplash.com/photo-1586773860418-d37222d8fce3?w=1000&h=660&fit=crop&q=75', 30, 25, 6),
  ('d0d0d0d0-0000-4000-8000-0000000000c6', 'clinic', 'عيادة لافابيس', 'Lavapiés Clinic', 'ساحة لافابيس، وسط المدينة', 'Plaza de Lavapiés, Centro', '+34 000 000 006', 'https://images.unsplash.com/photo-1538108149393-fbbd81895907?w=1000&h=660&fit=crop&q=75', 15, 10, 9),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'salon', 'الكوافير الإسباني', 'Spanish Coiffure', 'شارع سيرانو، سالامانكا', 'Calle de Serrano, Salamanca', '+34 000 000 007', 'https://images.unsplash.com/photo-1521590832167-7bcbfaa6381f?w=1000&h=660&fit=crop&q=75', 30, 10, 7),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'court', 'نادي تشامبيري للبادل', 'Chamberí Padel Club', 'شارع برافو موريو، تشامبيري', 'Calle de Bravo Murillo, Chamberí', '+34 000 000 008', 'https://images.unsplash.com/photo-1646649853703-7645147474ba?w=1000&h=660&fit=crop&q=75', 30, 10, 4),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'spa', 'حمّام وسبا أتوتشا', 'Atocha Hammam & Spa', 'شارع أتوتشا، وسط المدينة', 'Calle de Atocha, Centro', '+34 000 000 009', 'https://images.unsplash.com/photo-1540555700478-4be289fbecef?w=1000&h=660&fit=crop&q=75', 30, 15, 5),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'gym', 'مالاسانيا فيتنس', 'Malasaña Fitness Studio', 'شارع فوينكارال، مالاسانيا', 'Calle de Fuencarral, Malasaña', '+34 000 000 010', 'https://images.unsplash.com/photo-1540497077202-7c8a3999166f?w=1000&h=660&fit=crop&q=75', 30, 10, 8)
) as t(id, type, name, name_en, address, address_en, phone, image_url, slot, deposit, sort)
join auth.users u on u.email = 'owner@demo.app'
on conflict (id) do update set
  type = excluded.type, name = excluded.name, name_en = excluded.name_en,
  address = excluded.address, address_en = excluded.address_en, city = excluded.city, city_en = excluded.city_en,
  phone = excluded.phone, image_url = excluded.image_url, slot_minutes = excluded.slot_minutes,
  base_deposit = excluded.base_deposit, deposit_instructions = excluded.deposit_instructions,
  deposit_instructions_en = excluded.deposit_instructions_en, timezone = excluded.timezone,
  currency = excluded.currency, created_at = excluded.created_at;

-- الدكاتره و الكوافيرات و الملاعب
insert into public.resources (business_id, name, name_en, created_at)
select t.business::uuid, t.name, t.name_en, timestamptz '2026-12-01 10:00+00' + make_interval(mins => t.sort)
from (values
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'د. لورا بيريث', 'Dr. Laura Pérez', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'فاطمة', 'Fátima', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c3', 'ملعب 1', 'Pitch 1', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'د. إلينا رويث', 'Dr. Elena Ruiz', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'د. خافيير مورينو', 'Dr. Javier Moreno', 1),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'د. مارتا جيل', 'Dr. Marta Gil', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'د. بابلو سانث', 'Dr. Pablo Sanz', 1),
  ('d0d0d0d0-0000-4000-8000-0000000000c6', 'د. أنا توريس', 'Dr. Ana Torres', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'كارمن', 'Carmen', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'دييجو', 'Diego', 1),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'ملعب بادل 1', 'Court 1', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'ملعب بادل 2', 'Court 2', 1),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'غرفة الأرجان', 'Argan room', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'غرفة الياسمين', 'Jasmine room', 1),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'سيرخيو', 'Sergio', 0),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'نوريا', 'Nuria', 1)
) as t(business, name, name_en, sort)
where not exists (select 1 from public.resources r where r.business_id = t.business::uuid and r.name_en = t.name_en);

insert into public.services (business_id, name, name_en, duration_minutes, price)
select t.business::uuid, t.name, t.name_en, t.mins, t.price
from (values
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'كشف', 'Check-up', 30, 45),
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'استشارة', 'Consultation', 15, 25),
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'تنظيف أسنان', 'Teeth cleaning', 45, 65),
  ('d0d0d0d0-0000-4000-8000-0000000000c1', 'تبييض أسنان', 'Teeth whitening', 60, 180),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'قص شعر', 'Haircut', 30, 35),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'صبغة', 'Hair coloring', 90, 85),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'سشوار', 'Blow-dry', 30, 22),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'علاج الشعر بزيت الأرجان', 'Argan oil treatment', 60, 55),
  ('d0d0d0d0-0000-4000-8000-0000000000c2', 'رسم حنة', 'Henna art', 45, 30),
  ('d0d0d0d0-0000-4000-8000-0000000000c3', 'ساعة ملعب', '1-hour pitch', 60, 45),
  ('d0d0d0d0-0000-4000-8000-0000000000c3', 'ساعة ونص', '90-minute pitch', 90, 60),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'كشف عام', 'General check-up', 30, 70),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'كشف قلب', 'Cardiology visit', 30, 120),
  ('d0d0d0d0-0000-4000-8000-0000000000c4', 'تحليل دم', 'Blood test', 15, 35),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'كشف أطفال', 'Pediatric visit', 30, 65),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'كشف جلدية', 'Dermatology visit', 30, 90),
  ('d0d0d0d0-0000-4000-8000-0000000000c5', 'علاج طبيعي', 'Physiotherapy', 45, 50),
  ('d0d0d0d0-0000-4000-8000-0000000000c6', 'كشف باطنة', 'GP visit', 15, 40),
  ('d0d0d0d0-0000-4000-8000-0000000000c6', 'تطعيم', 'Vaccination', 15, 25),
  ('d0d0d0d0-0000-4000-8000-0000000000c6', 'استشارة تغذية', 'Nutrition consultation', 30, 45),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'قص شعر حريمي', 'Women''s haircut', 45, 38),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'قص شعر رجالي', 'Men''s haircut', 30, 20),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'تسريحة فلامنكو', 'Flamenco updo', 60, 60),
  ('d0d0d0d0-0000-4000-8000-0000000000c7', 'بالياج', 'Balayage', 120, 110),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'ساعة بادل', '1-hour court', 60, 28),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'ساعة ونص بادل', '90-minute court', 90, 40),
  ('d0d0d0d0-0000-4000-8000-0000000000c8', 'حصة مع مدرب', 'Lesson with a coach', 60, 45),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'جلسة حمّام', 'Hammam session', 90, 39),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'مساج استرخاء', 'Relaxing massage', 60, 60),
  ('d0d0d0d0-0000-4000-8000-0000000000c9', 'مساج بزيت الأرجان', 'Argan oil massage', 90, 85),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'تدريب شخصي', 'Personal training', 60, 40),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'حصة يوجا', 'Yoga class', 60, 15),
  ('d0d0d0d0-0000-4000-8000-0000000000ca', 'حصة هيت', 'HIIT class', 45, 14)
) as t(business, name, name_en, mins, price)
where not exists (select 1 from public.services s where s.business_id = t.business::uuid and s.name_en = t.name_en);

-- مواعيد العمل حسب نوع المكان، و 0 هو الاحد
insert into public.working_hours (resource_id, weekday, start_time, end_time)
select r.id, d, h.opens::time, h.closes::time
from public.resources r
join public.businesses b on b.id = r.business_id
join (values
  ('clinic', 1, 5, '09:00', '20:00'),
  ('salon',  1, 6, '10:00', '20:00'),
  ('court',  0, 6, '09:00', '23:00'),
  ('spa',    0, 6, '10:00', '22:00'),
  ('gym',    0, 6, '07:00', '22:00')
) as h(type, first_day, last_day, opens, closes) on h.type = b.type
cross join lateral generate_series(h.first_day, h.last_day) d
where b.id::text like 'd0d0d0d0-0000-4000-8000-0000000000%'
  and not exists (select 1 from public.working_hours w where w.resource_id = r.id and w.weekday = d);
