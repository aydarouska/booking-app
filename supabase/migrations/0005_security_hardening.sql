-- =====================================================================
-- حجزي (Hagzy) — الملف 5: تقوية الأمان (بعد تقرير Security Advisor بتاع Supabase)
-- =====================================================================

-- search_path ثابت = محدش يقدر يعمل دالة بنفس الاسم في schema تانية ويخدع الدالة دي
alter function public.deposit_for(text, int, numeric, numeric) set search_path = public;

-- الدوال دي محتاجة تسجيل دخول: نقفلها على الزوار (anon)
-- وكل دالة منهم جواها بتتأكد كمان إن المستخدم صاحب الحق (auth.uid())
revoke execute on function public.accept_waitlist_offer(uuid) from public, anon;
revoke execute on function public.book_slot(uuid, uuid, timestamptz, text) from public, anon;
revoke execute on function public.business_stats(uuid, date, date) from public, anon;
revoke execute on function public.cancel_booking(uuid) from public, anon;
revoke execute on function public.confirm_deposit(uuid) from public, anon;
revoke execute on function public.get_available_slots(uuid, uuid, date) from public, anon;
revoke execute on function public.owner_set_status(uuid, text) from public, anon;
revoke execute on function public.preview_deposit(uuid, numeric) from public, anon;
revoke execute on function public.setup_default_business(uuid) from public, anon;
revoke execute on function public.is_owner_of(uuid) from public, anon;

-- ونأكد صراحةً إن المستخدم المسجل يقدر يناديهم
-- (من غير السطر ده، الـ revoke من public كان ممكن يقفلهم على الكل في Postgres عادي)
grant execute on function public.accept_waitlist_offer(uuid) to authenticated;
grant execute on function public.book_slot(uuid, uuid, timestamptz, text) to authenticated;
grant execute on function public.business_stats(uuid, date, date) to authenticated;
grant execute on function public.cancel_booking(uuid) to authenticated;
grant execute on function public.confirm_deposit(uuid) to authenticated;
grant execute on function public.get_available_slots(uuid, uuid, date) to authenticated;
grant execute on function public.owner_set_status(uuid, text) to authenticated;
grant execute on function public.preview_deposit(uuid, numeric) to authenticated;
grant execute on function public.setup_default_business(uuid) to authenticated;
grant execute on function public.is_owner_of(uuid) to authenticated;

-- دوال التريجرز بتشتغل لوحدها مع الأحداث، ومفيش أي سبب حد يناديها من التطبيق
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.on_booking_cancelled() from public, anon, authenticated;
revoke execute on function public.on_review_inserted() from public, anon, authenticated;

-- نقل الإضافة برا schema public (توصية Supabase) — قيد منع التداخل بيفضل شغال عادي
create schema if not exists extensions;
alter extension btree_gist set schema extensions;
