-- Öğrenci panelinde sınıf "5-A / Öğretmen Adı" görünsün diye.
-- Supabase SQL Editor'da bir kez çalıştırılır (schema.sql'de de vardır).

-- Öğrencinin kendi sınıfını açan öğretmenin adı (öğrenci öğretmen profilini
-- okuyamaz; yalnız adı döner, e-postayı değil). p_code öğrencinin kendi
-- sınıfı değilse, sınıfı yoksa ya da ad boşsa null.
create or replace function public.my_class_teacher(p_code text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select nullif(btrim(t.display_name), '')
    from public.profiles me
    join public.classes c on c.code = me.class_id
    join public.profiles t on t.id = c.teacher_id
   where me.id = (select auth.uid())
     and c.code = upper(btrim(p_code));
$$;

revoke execute on function public.my_class_teacher(text) from public, anon;
grant execute on function public.my_class_teacher(text) to authenticated;
