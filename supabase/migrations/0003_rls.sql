-- =====================================================================
-- حجزي (Hagzy) — الملف 3: صلاحيات الصفوف (Row Level Security)
-- القاعدة: كل جدول مقفول، وبنفتح بس اللي محتاجينه
-- الحجز والإلغاء والتأكيد بيعدوا من الدوال (security definer) مش insert/update مباشر
-- =====================================================================

alter table public.profiles      enable row level security;
alter table public.businesses    enable row level security;
alter table public.resources     enable row level security;
alter table public.services      enable row level security;
alter table public.working_hours enable row level security;
alter table public.bookings      enable row level security;
alter table public.reviews       enable row level security;
alter table public.waitlist      enable row level security;
alter table public.notifications enable row level security;

-- دالة مساعدة: هل المستخدم الحالي صاحب المكان ده؟ (بنستخدمها في سياسات كتير)
create or replace function public.is_owner_of(p_business uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from businesses where id = p_business and owner_id = auth.uid());
$$;

-- ---------------- profiles ----------------
-- كل واحد يشوف ويعدّل بياناته بس
-- + صاحب المكان يشوف اسم وموبايل العملاء اللي حاجزين عنده (عشان يكلمهم)
drop policy if exists profiles_self_select on public.profiles;
create policy profiles_self_select on public.profiles for select using (
  id = auth.uid()
  or exists (
    select 1 from bookings bk join businesses b on b.id = bk.business_id
    where bk.customer_id = profiles.id and b.owner_id = auth.uid()
  )
  -- أسماء أصحاب التقييمات بتظهر للكل جنب التقييم
  or exists (select 1 from reviews r where r.customer_id = profiles.id)
);
drop policy if exists profiles_self_update on public.profiles;
create policy profiles_self_update on public.profiles for update
  using (id = auth.uid())
  -- ماينفعش حد يغير الـ role بتاعه بنفسه من التطبيق (شوف التريجر تحت)
  with check (id = auth.uid());

-- منع تغيير role من التطبيق
create or replace function public.prevent_role_change()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.role <> old.role and current_user = 'authenticated' then
    raise exception 'ROLE_CHANGE_NOT_ALLOWED';
  end if;
  return new;
end;
$$;
drop trigger if exists prevent_role_change_trg on public.profiles;
create trigger prevent_role_change_trg before update on public.profiles
  for each row execute function public.prevent_role_change();

-- ---------------- businesses ----------------
drop policy if exists businesses_read on public.businesses;
create policy businesses_read on public.businesses for select using (true);

drop policy if exists businesses_insert on public.businesses;
create policy businesses_insert on public.businesses for insert with check (
  owner_id = auth.uid()
  and exists (select 1 from profiles where id = auth.uid() and role = 'owner')
);

drop policy if exists businesses_update on public.businesses;
create policy businesses_update on public.businesses for update
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- ---------------- resources / services / working_hours ----------------
-- القراءة للكل (العميل محتاج يشوفها عشان يحجز)، والتعديل لصاحب المكان بس
drop policy if exists resources_read on public.resources;
create policy resources_read on public.resources for select using (true);
drop policy if exists resources_write on public.resources;
create policy resources_write on public.resources for all
  using (public.is_owner_of(business_id)) with check (public.is_owner_of(business_id));

drop policy if exists services_read on public.services;
create policy services_read on public.services for select using (true);
drop policy if exists services_write on public.services;
create policy services_write on public.services for all
  using (public.is_owner_of(business_id)) with check (public.is_owner_of(business_id));

drop policy if exists hours_read on public.working_hours;
create policy hours_read on public.working_hours for select using (true);
drop policy if exists hours_write on public.working_hours;
create policy hours_write on public.working_hours for all
  using (exists (select 1 from resources r where r.id = resource_id and public.is_owner_of(r.business_id)))
  with check (exists (select 1 from resources r where r.id = resource_id and public.is_owner_of(r.business_id)));

-- ---------------- bookings ----------------
-- العميل يشوف حجوزاته، وصاحب المكان يشوف حجوزات مكانه
-- مفيش insert/update policy = مفيش طريقة غير الدوال (book_slot / cancel_booking ...)
drop policy if exists bookings_read on public.bookings;
create policy bookings_read on public.bookings for select
  using (customer_id = auth.uid() or public.is_owner_of(business_id));

-- ---------------- reviews ----------------
drop policy if exists reviews_read on public.reviews;
create policy reviews_read on public.reviews for select using (true);

drop policy if exists reviews_insert on public.reviews;
create policy reviews_insert on public.reviews for insert with check (
  customer_id = auth.uid()
  -- التقييم مسموح بس على حجز بتاعي، خلص فعلاً، وفي نفس المكان
  and exists (
    select 1 from bookings b
    where b.id = booking_id
      and b.customer_id = auth.uid()
      and b.status = 'completed'
      and b.business_id = reviews.business_id
  )
);

-- ---------------- waitlist ----------------
drop policy if exists waitlist_read on public.waitlist;
create policy waitlist_read on public.waitlist for select
  using (customer_id = auth.uid() or public.is_owner_of(business_id));

drop policy if exists waitlist_insert on public.waitlist;
create policy waitlist_insert on public.waitlist for insert with check (
  customer_id = auth.uid() and status = 'waiting'
);

-- العميل يقدر يخرج من القايمة بس (يحولها cancelled)
drop policy if exists waitlist_cancel on public.waitlist;
create policy waitlist_cancel on public.waitlist for update
  using (customer_id = auth.uid())
  with check (customer_id = auth.uid() and status = 'cancelled');

-- ---------------- notifications ----------------
drop policy if exists notifications_read on public.notifications;
create policy notifications_read on public.notifications for select using (user_id = auth.uid());

drop policy if exists notifications_mark_read on public.notifications;
create policy notifications_mark_read on public.notifications for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- =====================================================================
-- Realtime: الإشعارات والحجوزات بتوصل لايف للتطبيق من غير Refresh
-- =====================================================================
do $$
begin
  begin
    alter publication supabase_realtime add table public.notifications;
  exception when duplicate_object then null;  -- لو متضافة قبل كده نكمل عادي
  end;
  begin
    alter publication supabase_realtime add table public.bookings;
  exception when duplicate_object then null;
  end;
end $$;
