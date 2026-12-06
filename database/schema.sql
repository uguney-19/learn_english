-- =============================================================================
-- learn_english – PostgreSQL şeması (Supabase uyumlu)
--
-- Firebase (Firestore) yapısının ilişkisel karşılığı:
--
--   Firestore                         PostgreSQL
--   --------------------------------  ------------------------------------------
--   roles/{uid}                       user_roles
--   users/{uid}                       profiles
--   classes/{code}                    classes            (PK = katılma kodu)
--   words/{id}                        words
--   quizzes/{id}                      quizzes
--     .wordIds[]                      quiz_words         (sıralı, en çok 100)
--     .classIds[]                     quiz_classes       (boşsa herkese açık)
--   users/{uid}/quizResults/{id}      quiz_results
--   meta/content.wordsVersion         content_meta       (tetikleyiciyle artar)
--
-- Firestore güvenlik kuralları (firestore.rules) burada RLS politikalarına,
-- sütun yetkilerine ve tetikleyicilere çevrildi.
--
-- Kimlik doğrulama: Supabase Auth varsayıldı (auth.users, auth.uid(),
-- auth.jwt()). Tablolar ve kısıtlar düz PostgreSQL'dir; yalnızca 6. ve
-- sonraki bölümler Supabase'e özgüdür.
--
-- Tek seferde, boş bir veritabanında çalıştırılmak üzere yazıldı.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1. Türler ve yardımcı şema
-- -----------------------------------------------------------------------------

-- Rolü olmayan kullanıcı öğrencidir (Firestore'da roles belgesi olmaması gibi).
create type public.app_role as enum ('teacher', 'admin');

-- Avrupa Ortak Dil Çerçevesi seviyeleri. Enum sırası = A1 < A2 < … < C2,
-- böylece ORDER BY level doğru sıralar.
create type public.cefr_level as enum ('A1', 'A2', 'B1', 'B2', 'C1', 'C2');

-- RLS yardımcıları API'ye açılmayan ayrı bir şemada durur.
create schema if not exists private;

-- Karışması kolay harfler (0/O, 1/I) çıkarılmış 6 karakterlik katılma kodu.
-- gen_random_uuid() kriptografik rastgelelik verir; 256 % 32 = 0 olduğu için
-- dağılım eşittir. UUID'nin sürüm/varyant baytlarına (6, 8) dokunulmaz.
create function private.new_class_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(
           substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', get_byte(b, i) % 32 + 1, 1),
           '' order by i)
  from (select uuid_send(gen_random_uuid()) as b) s,
       generate_series(0, 5) as i;
$$;

-- updated_at sütunlarını güncel tutar.
create function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 2. Kullanıcılar ve roller
-- -----------------------------------------------------------------------------

-- users/{uid}: her giriş yapan kullanıcının profili (öğrenci, öğretmen, admin).
create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  email        text not null,
  display_name text not null default ''
               check (char_length(display_name) <= 60),
  class_id     text,  -- FK aşağıda, classes oluşturulduktan sonra eklenir
  created_at   timestamptz not null default now()
);

-- roles/{uid}: yalnızca öğretmen ve adminler için satır vardır.
create table public.user_roles (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  role    public.app_role not null
);

-- -----------------------------------------------------------------------------
-- 3. Sınıflar
-- -----------------------------------------------------------------------------

-- classes/{code}: birincil anahtar öğrencilerin girdiği katılma kodudur.
create table public.classes (
  code       text primary key default private.new_class_code()
             check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  name       text not null check (char_length(btrim(name)) between 1 and 60),
  -- Öğretmen silinmeden önce sınıfları başka öğretmene verilmeli ya da silinmeli.
  teacher_id uuid not null references public.profiles (id) on delete restrict,
  created_at timestamptz not null default now()
);

create index classes_teacher_id_idx on public.classes (teacher_id);

-- Sınıf silinince öğrenciler sınıfsız kalır (Firestore'da kod boşta kalıyordu).
alter table public.profiles
  add constraint profiles_class_id_fkey
  foreign key (class_id) references public.classes (code)
  on update cascade on delete set null;

create index profiles_class_id_idx on public.profiles (class_id);

-- -----------------------------------------------------------------------------
-- 4. Kelimeler
-- -----------------------------------------------------------------------------

create table public.words (
  id         bigint generated always as identity primary key,
  english    text not null check (char_length(btrim(english)) between 1 and 80),
  turkish    text not null check (char_length(btrim(turkish)) between 1 and 120),
  example    text not null default '' check (char_length(example) <= 300),
  category   text not null default '' check (char_length(category) <= 40),
  level      public.cefr_level,  -- null = seviyesiz (Firestore'da '')
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Aynı kelime iki kez eklenemez (CSV içe aktarma büyük/küçük harfe bakmaz).
create unique index words_english_lower_key on public.words (lower(btrim(english)));
create index words_created_by_idx on public.words (created_by);

create trigger words_touch_updated_at
  before update on public.words
  for each row execute function private.touch_updated_at();

-- meta/content: öğrenci uygulaması kelime listesini yalnızca sürüm değişince
-- yeniden indirir. Firestore'da panel sürümü elle artırıyordu; burada her
-- kelime değişikliğinde tetikleyici artırır, unutulamaz.
create table public.content_meta (
  id            boolean primary key default true check (id),  -- tek satır
  words_version bigint not null default 0,
  updated_at    timestamptz not null default now()
);

insert into public.content_meta default values;

create function private.bump_words_version()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.content_meta
     set words_version = words_version + 1,
         updated_at = now();
  return null;
end;
$$;

-- Deyim başına bir kez: 400 kelimelik içe aktarma sürümü 1 artırır.
create trigger words_bump_version
  after insert or update or delete on public.words
  for each statement execute function private.bump_words_version();

-- -----------------------------------------------------------------------------
-- 5. Quizler ve sonuçlar
-- -----------------------------------------------------------------------------

create table public.quizzes (
  id          bigint generated always as identity primary key,
  title       text not null check (char_length(btrim(title)) between 1 and 100),
  description text not null default '' check (char_length(description) <= 500),
  -- Birden çok seviye (ör. {A1,A2,C1}); boş olabilir.
  levels      public.cefr_level[] not null default '{}'
              check (cardinality(levels) <= 6),
  published   boolean not null default false,
  created_by  uuid references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index quizzes_created_by_idx on public.quizzes (created_by);
create index quizzes_published_idx on public.quizzes (id) where published;

create trigger quizzes_touch_updated_at
  before update on public.quizzes
  for each row execute function private.touch_updated_at();

-- quizzes.wordIds[]: sıralı kelime listesi. position 0..99 ve (quiz_id,
-- position) benzersiz olduğundan bir quizde en çok 100 kelime olabilir.
-- En az 2 kelime koşulunu uygulama denetler (kelime silinince quiz bozulmasın).
create table public.quiz_words (
  quiz_id  bigint not null references public.quizzes (id) on delete cascade,
  word_id  bigint not null references public.words (id) on delete cascade,
  position smallint not null check (position between 0 and 99),
  primary key (quiz_id, word_id),
  constraint quiz_words_position_key unique (quiz_id, position)
    deferrable initially deferred  -- sıra değiştirirken geçici çakışmaya izin ver
);

create index quiz_words_word_id_idx on public.quiz_words (word_id);

-- quizzes.classIds[]: quizi görecek sınıflar. Hiç satır yoksa herkes görür.
create table public.quiz_classes (
  quiz_id    bigint not null references public.quizzes (id) on delete cascade,
  class_code text not null references public.classes (code)
             on update cascade on delete cascade,
  primary key (quiz_id, class_code)
);

create index quiz_classes_class_code_idx on public.quiz_classes (class_code);

-- users/{uid}/quizResults/{id}: değiştirilemez, silinemez.
create table public.quiz_results (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  -- Hazır quiz çözüldüyse; rastgele quizde null. Quiz silinse de sonuç kalır.
  quiz_id     bigint references public.quizzes (id) on delete set null,
  quiz_title  text check (char_length(quiz_title) between 1 and 100),
  -- Öğrencinin o anki sınıfı; tetikleyici profilden doldurur.
  class_code  text references public.classes (code)
              on update cascade on delete set null,
  score       smallint not null,
  total       smallint not null check (total between 1 and 100),
  -- Yanlış cevaplanan kelimelerin İngilizcesi.
  wrong_words text[] not null default '{}'
              check (cardinality(wrong_words) <= total),
  created_at  timestamptz not null default now(),
  check (score between 0 and total)
);

-- Öğrencinin kendi geçmişi, sınıf panosu ve admin panosu (en yeni önce).
create index quiz_results_user_created_idx  on public.quiz_results (user_id, created_at desc);
create index quiz_results_class_created_idx on public.quiz_results (class_code, created_at desc);
create index quiz_results_created_idx       on public.quiz_results (created_at desc);
create index quiz_results_quiz_id_idx       on public.quiz_results (quiz_id);

-- Sınıf ve zaman istemciden alınmaz (başka sınıfa ya da geçmişe sonuç yazılamaz).
create function private.fill_quiz_result()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select p.class_id into new.class_code
    from public.profiles p
   where p.id = new.user_id;
  new.created_at := now();
  return new;
end;
$$;

create trigger quiz_results_fill
  before insert on public.quiz_results
  for each row execute function private.fill_quiz_result();

-- =============================================================================
-- Buradan sonrası Supabase'e özgüdür (auth şeması, anon/authenticated rolleri).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 6. Yeni kullanıcıya otomatik profil (uygulamadaki ensureProfile yerine)
-- -----------------------------------------------------------------------------

create function private.handle_new_user()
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

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

create function private.sync_user_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles set email = coalesce(new.email, '') where id = new.id;
  return new;
end;
$$;

create trigger on_auth_user_email_changed
  after update of email on auth.users
  for each row
  when (old.email is distinct from new.email)
  execute function private.sync_user_email();

-- -----------------------------------------------------------------------------
-- 7. RLS yardımcıları
--
-- SECURITY DEFINER: RLS'ye takılmadan rol/sınıf tablolarını okurlar, ama
-- yalnızca çağıranın kendisi (auth.uid()) hakkında bilgi verirler.
-- Politikalarda (select …) içine alınarak sorgu başına bir kez çalışırlar.
-- -----------------------------------------------------------------------------

create function private.my_role()
returns public.app_role
language sql stable security definer set search_path = ''
as $$
  select role from public.user_roles where user_id = (select auth.uid());
$$;

create function private.is_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce(private.my_role() = 'admin', false);
$$;

create function private.is_teacher()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce(private.my_role() = 'teacher', false);
$$;

create function private.is_staff()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select private.my_role() is not null;
$$;

-- Verilen kullanıcı öğretmen ya da admin mi? (admin başkası adına sınıf açarken)
create function private.is_staff_user(uid uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.user_roles where user_id = uid);
$$;

-- Çağıran öğretmenin sınıf kodları (admin için boş; admin ayrıca denetlenir).
create function private.my_taught_classes()
returns setof text
language sql stable security definer set search_path = ''
as $$
  select c.code
    from public.classes c
   where c.teacher_id = (select auth.uid())
     and private.is_teacher();
$$;

-- Çağıranın (öğrencinin) sınıfı.
create function private.my_class_code()
returns text
language sql stable security definer set search_path = ''
as $$
  select class_id from public.profiles where id = (select auth.uid());
$$;

-- Quiz sınıf hedefine göre çağırana açık mı? Hedef yoksa herkese açıktır.
-- quiz_classes'ı RLS dışında okur: öğrenci başka sınıfların hedef satırlarını
-- göremese de "hedefsiz" sanılmasın.
create function private.quiz_targets_me(qid bigint)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select not exists (select 1 from public.quiz_classes where quiz_id = qid)
      or exists (
           select 1 from public.quiz_classes
            where quiz_id = qid
              and class_code = private.my_class_code()
         );
$$;

-- Quizi değiştirebilir mi? Admin hepsini, öğretmen kendi oluşturduklarını.
create function private.can_edit_quiz(qid bigint)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select private.is_admin()
      or (private.is_teacher() and exists (
            select 1 from public.quizzes
             where id = qid and created_by = (select auth.uid())));
$$;

grant usage on schema private to authenticated;
revoke execute on all functions in schema private from public;
grant execute on function
  private.my_role(), private.is_admin(), private.is_teacher(), private.is_staff(),
  private.is_staff_user(uuid), private.my_taught_classes(), private.my_class_code(),
  private.quiz_targets_me(bigint), private.can_edit_quiz(bigint),
  private.new_class_code()
to authenticated;

-- -----------------------------------------------------------------------------
-- 8. Yetkiler: önce her şeyi kapat, sonra gerekeni aç
-- -----------------------------------------------------------------------------

revoke all on all tables in schema public from anon, authenticated;

grant select, insert, delete               on public.user_roles   to authenticated;
grant update (role)                        on public.user_roles   to authenticated;
grant select                               on public.profiles     to authenticated;
grant update (display_name, class_id)      on public.profiles     to authenticated;
grant select, insert, delete               on public.classes      to authenticated;
grant update (name, teacher_id)            on public.classes      to authenticated;
grant select, insert, delete               on public.words        to authenticated;
grant update (english, turkish, example, category, level)
                                           on public.words        to authenticated;
grant select                               on public.content_meta to authenticated;
grant select, insert, delete               on public.quizzes      to authenticated;
grant update (title, description, levels, published)
                                           on public.quizzes      to authenticated;
grant select, insert, update, delete       on public.quiz_words   to authenticated;
grant select, insert, delete               on public.quiz_classes to authenticated;
grant select, insert                       on public.quiz_results to authenticated;

-- -----------------------------------------------------------------------------
-- 9. RLS politikaları (firestore.rules karşılığı)
-- -----------------------------------------------------------------------------

alter table public.user_roles   enable row level security;
alter table public.profiles     enable row level security;
alter table public.classes      enable row level security;
alter table public.words        enable row level security;
alter table public.content_meta enable row level security;
alter table public.quizzes      enable row level security;
alter table public.quiz_words   enable row level security;
alter table public.quiz_classes enable row level security;
alter table public.quiz_results enable row level security;

-- ---- user_roles: kişi kendi rolünü, admin hepsini görür; yalnız admin yazar.
create policy user_roles_select on public.user_roles for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin()));
create policy user_roles_insert on public.user_roles for insert to authenticated
  with check ((select private.is_admin()));
create policy user_roles_update on public.user_roles for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
-- Admin kendi rolünü silemez (panelin kilitlenmesini önler).
create policy user_roles_delete on public.user_roles for delete to authenticated
  using ((select private.is_admin()) and user_id <> (select auth.uid()));

-- ---- profiles: kendisi, admin ve sınıfının öğretmeni okur.
create policy profiles_select on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or (select private.is_admin())
    or class_id in (select private.my_taught_classes())
  );
-- Kendisi adını değiştirir; admin herkesi başka sınıfa taşıyabilir.
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid()) or (select private.is_admin()))
  with check (id = (select auth.uid()) or (select private.is_admin()));

-- Öğrenci sınıfını doğrudan değiştiremez, yalnızca join_class() ile katılır
-- (kod tahmin etmeyi zorlaştırır) ya da sınıftan ayrılır (null).
create function private.guard_profile_class()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.class_id is distinct from old.class_id
     and new.class_id is not null
     and current_user = 'authenticated'      -- join_class() içinde sahibi olur
     and not private.is_admin() then
    raise exception 'Sınıfa katılmak için join_class() kullanın.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger profiles_guard_class
  before update of class_id on public.profiles
  for each row execute function private.guard_profile_class();

-- ---- classes: öğrenci yalnız kendi sınıfını, öğretmen kendi sınıflarını,
-- admin hepsini görür. (Firestore'da kodla tek tek okunabiliyordu; burada
-- katılma join_class() ile yapılır, sınıf listesi sızmaz.)
create policy classes_select on public.classes for select to authenticated
  using (
    (select private.is_admin())
    or teacher_id = (select auth.uid())
    or code = (select private.my_class_code())
  );
create policy classes_insert on public.classes for insert to authenticated
  with check (
    (select private.is_staff())
    and (teacher_id = (select auth.uid())
         or ((select private.is_admin()) and private.is_staff_user(teacher_id)))
  );
-- Öğretmen kendi sınıfının adını değiştirir; sınıfı başkasına yalnız admin verir.
create policy classes_update on public.classes for update to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and teacher_id = (select auth.uid())))
  with check ((select private.is_admin()) or teacher_id = (select auth.uid()));
create policy classes_delete on public.classes for delete to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and teacher_id = (select auth.uid())));

-- ---- words: giriş yapan okur; öğretmen/admin ekler; ekleyen ya da admin değiştirir.
create policy words_select on public.words for select to authenticated
  using (true);
create policy words_insert on public.words for insert to authenticated
  with check ((select private.is_staff()) and created_by = (select auth.uid()));
create policy words_update on public.words for update to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and created_by = (select auth.uid())));
create policy words_delete on public.words for delete to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and created_by = (select auth.uid())));

-- ---- content_meta: herkes okur; yalnız tetikleyici yazar.
create policy content_meta_select on public.content_meta for select to authenticated
  using (true);

-- ---- quizzes: öğretmen/admin hepsini; öğrenci yayındaki ve kendisine açık
-- olanları görür. (Firestore'da sınıf süzmesi istemcide yapılıyordu; burada
-- veritabanı uygular.)
create policy quizzes_select on public.quizzes for select to authenticated
  using (
    (select private.is_staff())
    or (published and private.quiz_targets_me(id))
  );
create policy quizzes_insert on public.quizzes for insert to authenticated
  with check ((select private.is_staff()) and created_by = (select auth.uid()));
create policy quizzes_update on public.quizzes for update to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and created_by = (select auth.uid())));
create policy quizzes_delete on public.quizzes for delete to authenticated
  using ((select private.is_admin())
         or ((select private.is_teacher()) and created_by = (select auth.uid())));

-- ---- quiz_words: quizi görebilen okur; quizi değiştirebilen yazar.
create policy quiz_words_select on public.quiz_words for select to authenticated
  using (exists (select 1 from public.quizzes q where q.id = quiz_id));
create policy quiz_words_insert on public.quiz_words for insert to authenticated
  with check (private.can_edit_quiz(quiz_id));
create policy quiz_words_update on public.quiz_words for update to authenticated
  using (private.can_edit_quiz(quiz_id)) with check (private.can_edit_quiz(quiz_id));
create policy quiz_words_delete on public.quiz_words for delete to authenticated
  using (private.can_edit_quiz(quiz_id));

-- ---- quiz_classes: öğretmen/admin hepsini, öğrenci kendi sınıfınınkini görür.
create policy quiz_classes_select on public.quiz_classes for select to authenticated
  using ((select private.is_staff()) or class_code = (select private.my_class_code()));
-- Öğretmen quizi yalnızca kendi sınıflarına atayabilir; admin her sınıfa.
create policy quiz_classes_insert on public.quiz_classes for insert to authenticated
  with check (
    private.can_edit_quiz(quiz_id)
    and ((select private.is_admin())
         or class_code in (select private.my_taught_classes()))
  );
create policy quiz_classes_delete on public.quiz_classes for delete to authenticated
  using (private.can_edit_quiz(quiz_id));

-- Bir quiz en çok 10 sınıfa (öğretmen eklerken 5) atanabilir.
create function private.limit_quiz_classes()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  max_classes int := case when private.is_admin() then 10 else 5 end;
begin
  if (select count(*) from public.quiz_classes where quiz_id = new.quiz_id)
       >= max_classes then
    raise exception 'Bir quiz en fazla % sınıfa atanabilir.', max_classes
      using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger quiz_classes_limit
  before insert on public.quiz_classes
  for each row execute function private.limit_quiz_classes();

-- ---- quiz_results: öğrenci kendi sonucunu ekler ve okur; sınıfının öğretmeni
-- ve admin okur. Güncelleme/silme yetkisi verilmedi.
create policy quiz_results_select on public.quiz_results for select to authenticated
  using (
    user_id = (select auth.uid())
    or (select private.is_admin())
    or class_code in (select private.my_taught_classes())
  );
create policy quiz_results_insert on public.quiz_results for insert to authenticated
  with check (user_id = (select auth.uid()));

-- -----------------------------------------------------------------------------
-- 10. Uygulamanın çağıracağı fonksiyon (RPC)
-- -----------------------------------------------------------------------------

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

-- Öğrenciyi katılma koduyla sınıfa ekler; sınıfın adını döner.
create function public.join_class(p_code text)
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

-- Quizi kelimeleri ve hedef sınıflarıyla tek işlemde kaydeder; yeni quizin
-- kimliğini döner. SECURITY INVOKER: tüm RLS politikaları uygulanır (öğretmen
-- yalnız kendi quizini düzenler, yalnız kendi sınıflarına atar). Değişmeyen
-- sınıf hedefleri silinip yeniden eklenmez; böylece admin'in eklediği sınıflar
-- öğretmenin düzenlemesini engellemez.
create function public.save_quiz(
  p_id          bigint,
  p_title       text,
  p_description text,
  p_levels      public.cefr_level[],
  p_published   boolean,
  p_word_ids    bigint[],
  p_class_codes text[]
)
returns bigint
language plpgsql
security invoker
set search_path = ''
as $$
declare
  qid bigint;
  n   int := (select count(distinct w) from unnest(p_word_ids) as w);
begin
  if n < 2 or n > 100 then
    raise exception 'En az 2, en fazla 100 kelime seç.' using errcode = '23514';
  end if;

  if p_id is null then
    insert into public.quizzes (title, description, levels, published, created_by)
    values (p_title, coalesce(p_description, ''), coalesce(p_levels, '{}'),
            coalesce(p_published, false), (select auth.uid()))
    returning id into qid;
  else
    update public.quizzes
       set title = p_title,
           description = coalesce(p_description, ''),
           levels = coalesce(p_levels, '{}'),
           published = coalesce(p_published, false)
     where id = p_id
    returning id into qid;
    if qid is null then
      raise exception 'Quiz bulunamadı ya da düzenleme yetkin yok.' using errcode = '42501';
    end if;
  end if;

  -- Kelimeler verilen sırayla (yinelenenler bir kez).
  delete from public.quiz_words where quiz_id = qid;
  insert into public.quiz_words (quiz_id, word_id, position)
  select qid, w, (row_number() over (order by first_pos) - 1)::smallint
    from (select w, min(o) as first_pos
            from unnest(p_word_ids) with ordinality as t(w, o)
           group by w) x;

  delete from public.quiz_classes
   where quiz_id = qid
     and class_code <> all (coalesce(p_class_codes, '{}'));
  -- Yalnızca yeni hedefler eklenir (RLS, ON CONFLICT'ten önce denetlendiği
  -- için var olanları yeniden eklemeye çalışmak öğretmende hata verirdi).
  insert into public.quiz_classes (quiz_id, class_code)
  select distinct qid, c from unnest(coalesce(p_class_codes, '{}')) as c
   where not exists (select 1 from public.quiz_classes qc
                      where qc.quiz_id = qid and qc.class_code = c);

  return qid;
end;
$$;

revoke execute on function public.save_quiz(bigint, text, text, public.cefr_level[], boolean, bigint[], text[])
  from public, anon;
grant execute on function public.save_quiz(bigint, text, text, public.cefr_level[], boolean, bigint[], text[])
  to authenticated;

-- -----------------------------------------------------------------------------
-- 11. Canlı güncellemeler (Firestore snapshots() karşılığı)
-- -----------------------------------------------------------------------------
-- Uygulamalar değişiklik bildirimini yalnızca "yeniden oku" işareti olarak
-- kullanır; satırlar yine RLS'li sorgularla okunur. Yerel testte bu yayın
-- yoktur, o yüzden yalnızca varsa eklenir.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table
      public.words, public.quizzes, public.quiz_words, public.quiz_classes,
      public.classes, public.profiles, public.user_roles, public.quiz_results;
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- İlk admin (Firestore'da konsoldan roles belgesi eklemek gibi), SQL
-- düzenleyicisinde bir kez:
--   insert into public.user_roles (user_id, role)
--   select id, 'admin' from auth.users where email = 'admin@okul.com';
-- -----------------------------------------------------------------------------

commit;
