-- Profili silinmiş kullanıcılar için: profil yoksa yeniden oluşturan
-- ensure_profile() eklenir, join_class() önce profili garanti eder ve
-- profili eksik tüm kullanıcıların profili geri yazılır.
-- Supabase SQL Editor'da bir kez çalıştırılır (schema.sql'de de vardır).

-- Giriş yapan kullanıcının profili yoksa (ör. tablodan elle silindiyse)
-- auth.users'tan yeniden oluşturur. Uygulama profil bulamayınca çağırır.
create or replace function public.ensure_profile()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'Giriş yapmalısın.' using errcode = '42501';
  end if;
  insert into public.profiles (id, email, display_name)
  select u.id,
         coalesce(u.email, ''),
         left(btrim(coalesce(u.raw_user_meta_data ->> 'full_name',
                             u.raw_user_meta_data ->> 'name', '')), 60)
    from auth.users u
   where u.id = (select auth.uid())
  on conflict (id) do nothing;
end;
$$;

revoke execute on function public.ensure_profile() from public, anon;
grant execute on function public.ensure_profile() to authenticated;

-- Öğrenciyi katılma koduyla sınıfa ekler; sınıfın adını döner.
create or replace function public.join_class(p_code text)
returns public.classes
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.classes;
begin
  if (select auth.uid()) is null then
    raise exception 'Giriş yapmalısın.' using errcode = '42501';
  end if;
  select * into c from public.classes where code = upper(btrim(p_code));
  if not found then
    raise exception 'Bu kodla bir sınıf bulunamadı.' using errcode = 'P0002';
  end if;
  perform public.ensure_profile();
  update public.profiles set class_id = c.code where id = (select auth.uid());
  return c;
end;
$$;

revoke execute on function public.join_class(text) from public, anon;
grant execute on function public.join_class(text) to authenticated;

-- Profili olmayan mevcut kullanıcılar (sınıfsız olarak; kodu yeniden girerler).
insert into public.profiles (id, email, display_name)
select u.id,
       coalesce(u.email, ''),
       left(btrim(coalesce(u.raw_user_meta_data ->> 'full_name',
                           u.raw_user_meta_data ->> 'name', '')), 60)
  from auth.users u
 where not exists (select 1 from public.profiles p where p.id = u.id)
on conflict (id) do nothing;
