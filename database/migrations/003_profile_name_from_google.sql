-- Google ile ilk girişte profilin adı Google hesabındaki ad-soyaddan gelir.
-- Supabase SQL Editor'da bir kez çalıştırılır (schema.sql'de de vardır).
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Google ile girişte ad-soyad profile yazılır (öğretmen e-posta yerine adı görür).
  insert into public.profiles (id, email, display_name)
  values (
    new.id,
    coalesce(new.email, ''),
    left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name',
                        new.raw_user_meta_data ->> 'name', '')), 60)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
