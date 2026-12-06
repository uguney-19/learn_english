-- Yerel test için Supabase'in sağladığı parçaların küçük bir taklidi:
-- anon/authenticated rolleri, auth.users tablosu, auth.uid() ve auth.jwt().
-- Gerçek Supabase projesinde ÇALIŞTIRMAYIN; orada bunlar zaten vardır.

-- Roller kümede ortaktır; ikinci çalıştırmada yeniden oluşturma.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
end $$;
grant usage on schema public to anon, authenticated;

create schema auth;
grant usage on schema auth to anon, authenticated;

create table auth.users (
  id                 uuid primary key default gen_random_uuid(),
  email              text,
  raw_user_meta_data jsonb not null default '{}'
);

-- Testler kimliği `set request.jwt.claim.sub = '<uuid>'` ile ayarlar.
create function auth.uid() returns uuid
language sql stable
as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;

create function auth.jwt() returns jsonb
language sql stable
as $$
  select jsonb_build_object('sub', auth.uid());
$$;

grant execute on function auth.uid(), auth.jwt() to anon, authenticated;
