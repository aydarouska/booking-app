-- =====================================================================
-- حجزي (Hagzy) — الملف 4: المهام الدورية
-- لو الأمر الأول فشل: Supabase Dashboard → Database → Extensions → فعّل pg_cron
-- =====================================================================
create extension if not exists pg_cron;

-- لو الجدولة موجودة قبل كده نشيلها الأول عشان مانكررهاش
select cron.unschedule(jobid) from cron.job where jobname = 'hagzy-expire-jobs';

-- '* * * * *' = كل دقيقة
-- بتلغي حجوزات العربون المتأخرة، وبتنقل عروض قائمة الانتظار اللي خلص وقتها للي بعده
select cron.schedule('hagzy-expire-jobs', '* * * * *', $$ select public.expire_jobs(); $$);
