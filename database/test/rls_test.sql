-- schema.sql için RLS ve kısıt testleri (firestore-tests/rules.test.mjs karşılığı).
-- Çalıştırma: database/test/run.sh
-- Her satır "ok …" ya da "FAIL …" yazar; sonda özet çıkar.

\set ON_ERROR_STOP 1
\set QUIET 1
set client_min_messages = notice;

-- ---------------------------------------------------------------------------
-- Test yardımcıları (çağıranın yetkileriyle çalışır, RLS uygulanır)
-- ---------------------------------------------------------------------------
create schema test;
create table test.results (ok boolean, name text);
grant usage on schema test to anon, authenticated;
grant insert on test.results to anon, authenticated;

create function test.record(passed boolean, name text, detail text default '')
returns void language plpgsql as $$
begin
  insert into test.results values (passed, name);
  raise notice '%', (case when passed then 'ok   ' else 'FAIL ' end) || name
    || (case when passed or detail = '' then '' else ' — ' || detail end);
end $$;

-- Komut hatasız çalışmalı ve en az bir satırı etkilemeli.
create function test.ok(sql text, name text) returns void language plpgsql as $$
declare n bigint;
begin
  execute sql;
  get diagnostics n = row_count;
  perform test.record(n > 0, name, 'hiç satır etkilenmedi');
exception when others then
  perform test.record(false, name, sqlerrm);
end $$;

-- Komut hata vermeli ya da (RLS süzdüğü için) hiçbir satırı etkilememeli.
create function test.denied(sql text, name text) returns void language plpgsql as $$
declare n bigint;
begin
  execute sql;
  get diagnostics n = row_count;
  perform test.record(n = 0, name, n || ' satır etkilendi');
exception when others then
  perform test.record(true, name);
end $$;

-- Sorgunun tek değeri beklenen olmalı.
create function test.eq(sql text, expected text, name text) returns void language plpgsql as $$
declare got text;
begin
  execute sql into got;
  perform test.record(got is not distinct from expected, name,
                      'beklenen ' || coalesce(expected, 'null') || ', gelen ' || coalesce(got, 'null'));
exception when others then
  perform test.record(false, name, sqlerrm);
end $$;

grant execute on all functions in schema test to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Örnek veri (yönetici olarak; RLS uygulanmaz)
-- ---------------------------------------------------------------------------
\set admin1 '''00000000-0000-0000-0000-0000000000a1'''
\set t1     '''00000000-0000-0000-0000-0000000000b1'''
\set t2     '''00000000-0000-0000-0000-0000000000b2'''
\set s1     '''00000000-0000-0000-0000-0000000000c1'''
\set s2     '''00000000-0000-0000-0000-0000000000c2'''
\set s3     '''00000000-0000-0000-0000-0000000000c3'''

insert into auth.users (id, email) values
  (:admin1, 'admin@okul.com'), (:t1, 't1@okul.com'), (:t2, 't2@okul.com'),
  (:s1, 's1@okul.com'), (:s2, 's2@okul.com'), (:s3, 's3@okul.com');

select test.eq('select count(*) from public.profiles', '6', 'yeni kullanıcıya profil otomatik açılır');


insert into public.user_roles values (:admin1, 'admin'), (:t1, 'teacher'), (:t2, 'teacher');
insert into public.classes (code, name, teacher_id) values
  ('AAAAAA', '5-A', :t1), ('BBBBBB', '6-B', :t2);
update public.profiles set class_id = 'AAAAAA', display_name = 'Ali' where id = :s1;
update public.profiles set class_id = 'BBBBBB' where id = :s2;
insert into public.words (english, turkish, level, created_by) overriding system value
  values ('cat', 'kedi', 'A1', :t1), ('dog', 'köpek', 'A1', :t2);
-- id'leri sabitle: 1 = cat (t1), 2 = dog (t2)
insert into public.quizzes (title, published, created_by) values
  ('Ünite 1', true, :t1),        -- 1: herkese açık
  ('Taslak', false, :t1),        -- 2: yayında değil
  ('Yalnız 6-B', true, :t2);     -- 3: yalnızca BBBBBB
insert into public.quiz_words values (1, 1, 0), (1, 2, 1), (2, 1, 0), (2, 2, 1), (3, 1, 0), (3, 2, 1);
insert into public.quiz_classes values (3, 'BBBBBB');
insert into public.quiz_results (user_id, score, total) values (:s1, 5, 10), (:s2, 7, 10), (:s3, 1, 2);

select test.eq($$select string_agg(coalesce(class_code, '-'), ',' order by id) from public.quiz_results$$,
               'AAAAAA,BBBBBB,-', 'sonuçtaki sınıf profilden doldurulur');
select test.eq('select words_version from public.content_meta', '1',
               'çok satırlı ekleme kelime sürümünü 1 artırır');

-- ---------------------------------------------------------------------------
-- Giriş yapmamış (anon)
-- ---------------------------------------------------------------------------
set role anon;
select test.denied('select * from public.words', 'giriş yapmayan kelimeleri okuyamaz');
select test.denied('select * from public.quizzes', 'giriş yapmayan quizleri okuyamaz');
reset role;

-- ---------------------------------------------------------------------------
-- Öğrenci s1 (sınıfı 5-A / AAAAAA)
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :s1, false);

select test.eq('select count(*) from public.words', '2', 'öğrenci kelimeleri okur');
select test.eq('select words_version from public.content_meta', '1', 'öğrenci kelime sürümünü okur');
select test.denied($$insert into public.words (english, turkish, created_by) values ('sun', 'güneş', auth.uid())$$,
                   'öğrenci kelime ekleyemez');
select test.denied($$update public.content_meta set words_version = 99$$, 'öğrenci sürümü değiştiremez');

select test.eq('select string_agg(title, ''|'' order by id) from public.quizzes', 'Ünite 1',
               'öğrenci yalnızca yayında ve kendisine açık quizleri görür');
select test.eq('select count(*) from public.quiz_words', '2', 'öğrenci yalnızca görebildiği quizin kelimelerini görür');
select test.denied($$update public.quizzes set published = true where id = 2$$, 'öğrenci quiz yayınlayamaz');

select test.eq('select count(*) from public.profiles', '1', 'öğrenci yalnızca kendi profilini görür');
select test.ok($$update public.profiles set display_name = 'Ali Can' where id = auth.uid()$$, 'öğrenci adını değiştirir');
select test.denied($$update public.profiles set display_name = 'x' where id = $$ || quote_literal(:s2),
                   'öğrenci başkasının profilini değiştiremez');
select test.denied($$update public.profiles set email = 'x@y.com' where id = auth.uid()$$, 'e-posta değiştirilemez');
select test.denied($$update public.profiles set class_id = 'BBBBBB' where id = auth.uid()$$,
                   'öğrenci sınıfını doğrudan değiştiremez');
select test.denied($$insert into public.user_roles values (auth.uid(), 'admin')$$, 'öğrenci kendine rol veremez');
select test.eq('select count(*) from public.user_roles', '0', 'öğrenci rol listesini göremez');

select test.eq('select string_agg(code, '','') from public.classes', 'AAAAAA', 'öğrenci yalnızca kendi sınıfını görür');
select test.denied($$insert into public.classes (name, teacher_id) values ('x', auth.uid())$$, 'öğrenci sınıf açamaz');

select test.ok($$insert into public.quiz_results (user_id, score, total, wrong_words, quiz_id, quiz_title)
                 values (auth.uid(), 8, 10, '{cat}', 1, 'Ünite 1')$$, 'öğrenci sonucunu kaydeder');
select test.eq('select count(*) from public.quiz_results', '2', 'öğrenci yalnızca kendi sonuçlarını görür');
select test.denied($$insert into public.quiz_results (user_id, score, total) values ($$ || quote_literal(:s2) || $$, 1, 1)$$,
                   'öğrenci başkası adına sonuç yazamaz');
select test.denied($$insert into public.quiz_results (user_id, score, total) values (auth.uid(), 11, 10)$$,
                   'puan toplamdan büyük olamaz');
select test.denied($$insert into public.quiz_results (user_id, score, total) values (auth.uid(), 0, 0)$$,
                   'toplam 0 olamaz');
select test.denied($$update public.quiz_results set score = 10 where user_id = auth.uid()$$, 'sonuç değiştirilemez');
select test.denied($$delete from public.quiz_results where user_id = auth.uid()$$, 'sonuç silinemez');

-- Sınıfa katılma ve ayrılma
select test.ok($$update public.profiles set class_id = null where id = auth.uid()$$, 'öğrenci sınıftan ayrılır');
select test.eq($$select (public.join_class(' bbbbbb ')).name$$, '6-B', 'öğrenci kodla sınıfa katılır');
select test.eq('select class_id from public.profiles where id = auth.uid()', 'BBBBBB', 'katılınca profildeki sınıf değişir');
select test.eq('select string_agg(title, ''|'' order by id) from public.quizzes', 'Ünite 1|Yalnız 6-B',
               'yeni sınıfa atanmış quiz görünür olur');
select test.denied($$select public.join_class('ZZZZZZ')$$, 'olmayan kodla katılınamaz');
reset role;
update public.profiles set class_id = 'AAAAAA' where id = :s1;

-- ---------------------------------------------------------------------------
-- Öğretmen t1 (sınıfı AAAAAA)
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :t1, false);

select test.eq('select count(*) from public.quizzes', '3', 'öğretmen taslaklar dahil tüm quizleri görür');
select test.eq('select string_agg(code, '','') from public.classes', 'AAAAAA', 'öğretmen yalnızca kendi sınıflarını görür');
select test.eq('select count(*) from public.profiles', '2', 'öğretmen kendisini ve sınıfındaki öğrenciyi görür');
select test.eq('select count(*) from public.quiz_results', '2', 'öğretmen yalnızca kendi sınıfının sonuçlarını görür');
select test.eq('select role::text from public.user_roles', 'teacher', 'öğretmen yalnızca kendi rolünü görür');

select test.ok($$insert into public.words (english, turkish, created_by) values ('sun', 'güneş', auth.uid())$$,
               'öğretmen kelime ekler');
select test.eq('select words_version from public.content_meta', '2', 'kelime eklenince sürüm artar');
select test.denied($$insert into public.words (english, turkish, created_by) values ('SUN ', 'güneş', auth.uid())$$,
                   'aynı kelime (büyük/küçük harf farklı) ikinci kez eklenemez');
select test.denied($$insert into public.words (english, turkish, created_by) values ('moon', 'ay', $$ || quote_literal(:t2) || ')',
                   'öğretmen başkası adına kelime ekleyemez');
select test.denied($$insert into public.words (english, turkish, created_by) values ('moon', '', auth.uid())$$,
                   'boş Türkçe reddedilir');
select test.denied($$insert into public.words (english, turkish, level, created_by) values ('moon', 'ay', 'Z9', auth.uid())$$,
                   'geçersiz seviye reddedilir');
select test.ok($$update public.words set turkish = 'pisi' where id = 1$$, 'öğretmen kendi kelimesini düzenler');
select test.denied($$update public.words set turkish = 'it' where id = 2$$, 'öğretmen başkasının kelimesini düzenleyemez');
select test.denied($$delete from public.words where id = 2$$, 'öğretmen başkasının kelimesini silemez');
select test.denied($$update public.words set created_by = null where id = 1$$, 'ekleyen bilgisi değiştirilemez');

select test.ok($$insert into public.classes (name, teacher_id) values ('7-C', auth.uid())$$,
               'öğretmen sınıf açar (kod otomatik)');
select test.eq($$select count(*) from public.classes where name = '7-C' and code ~ '^[A-HJ-NP-Z2-9]{6}$'$$, '1',
               'katılma kodu 6 karakter, karışan harf yok');
select test.denied($$insert into public.classes (name, teacher_id) values ('x', $$ || quote_literal(:t2) || ')',
                   'öğretmen başkası adına sınıf açamaz');
select test.ok($$update public.classes set name = '5-A Şubesi' where code = 'AAAAAA'$$, 'öğretmen kendi sınıfının adını değiştirir');
select test.denied($$update public.classes set teacher_id = $$ || quote_literal(:t2) || $$ where code = 'AAAAAA'$$,
                   'öğretmen sınıfını başkasına veremez');
select test.denied($$update public.classes set name = 'x' where code = 'BBBBBB'$$, 'öğretmen başkasının sınıfını değiştiremez');
select test.denied($$delete from public.classes where code = 'BBBBBB'$$, 'öğretmen başkasının sınıfını silemez');

select test.ok($$insert into public.quizzes (title, levels, created_by) values ('Yeni', '{A1,C1}', auth.uid())$$,
               'öğretmen birden çok seviyeli quiz oluşturur');
select test.denied($$insert into public.quizzes (title, levels, created_by) values ('x', '{A1,A2,B1,B2,C1,C2,A1}', auth.uid())$$,
                   '6''dan fazla seviye reddedilir');
select test.denied($$insert into public.quizzes (title, created_by) values ('', auth.uid())$$, 'boş başlık reddedilir');
select test.ok($$insert into public.quiz_classes values (4, 'AAAAAA')$$, 'öğretmen quizi kendi sınıfına atar');
select test.denied($$insert into public.quiz_classes values (4, 'BBBBBB')$$, 'öğretmen quizi başkasının sınıfına atayamaz');
select test.denied($$insert into public.quiz_classes values (3, 'AAAAAA')$$, 'öğretmen başkasının quizini değiştiremez');
select test.denied($$update public.quizzes set title = 'x' where id = 3$$, 'öğretmen başkasının quizini düzenleyemez');
select test.ok($$insert into public.quiz_words values (4, 1, 0), (4, 2, 1)$$, 'öğretmen quize kelime ekler');
select test.denied($$insert into public.quiz_words values (4, 3, 100)$$, 'bir quizde en fazla 100 kelime (sıra 0–99)');
select test.ok($$update public.quizzes set published = true where id = 4$$, 'öğretmen kendi quizini yayınlar');
reset role;

-- Öğretmenin sınıf sınırı (5) ve adminin (10)
insert into public.classes (code, name, teacher_id)
  select 'T' || lpad(g::text, 5, '2'), 'Ek ' || g, :t1 from generate_series(2, 7) g;
set role authenticated;
select set_config('request.jwt.claim.sub', :t1, false);
select test.ok($$insert into public.quiz_classes (quiz_id, class_code)
                 select 4, code from public.classes where name like 'Ek %' order by code limit 4$$,
               'öğretmen quizi 5 sınıfa kadar atar');
select test.denied($$insert into public.quiz_classes (quiz_id, class_code)
                     select 4, code from public.classes where name like 'Ek %' order by code desc limit 1$$,
                   'öğretmen 6. sınıfı ekleyemez');
reset role;

-- ---------------------------------------------------------------------------
-- Öğrenci s1, sınıfına atanmış yeni quizi görür
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :s1, false);
select test.eq('select string_agg(title, ''|'' order by id) from public.quizzes', 'Ünite 1|Yeni',
               'sınıfına atanan yayındaki quiz öğrenciye görünür');
reset role;

-- ---------------------------------------------------------------------------
-- save_quiz: tek işlemde quiz + kelimeler + sınıflar
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :t1, false);
select test.eq($$select public.save_quiz(null, 'RPC quiz', '', '{A2,A1}', true, array[(select id from public.words where english = 'cat'), (select id from public.words where english = 'sun'), (select id from public.words where english = 'cat')], '{AAAAAA}') is not null$$,
               'true', 'öğretmen save_quiz ile quiz oluşturur');
select test.eq($$select string_agg(w.english, ',' order by qw.position) from public.quiz_words qw
                  join public.words w on w.id = qw.word_id
                  where quiz_id = (select id from public.quizzes where title = 'RPC quiz')$$,
               'cat,sun', 'save_quiz kelimeleri sırayla ve tekilleştirerek yazar');
select test.denied($$select public.save_quiz(null, 'Tek', '', '{}', false, '{1}', '{}')$$,
                   'save_quiz en az 2 kelime ister');
select test.denied($$select public.save_quiz(3, 'Başkasının', '', '{}', true, array[(select id from public.words where english = 'cat'), (select id from public.words where english = 'sun')], '{}')$$,
                   'save_quiz ile başkasının quizi düzenlenemez');
select test.denied($$select public.save_quiz(null, 'Başka sınıf', '', '{}', true, array[(select id from public.words where english = 'cat'), (select id from public.words where english = 'sun')], '{BBBBBB}')$$,
                   'save_quiz ile başkasının sınıfına atanamaz');
select test.eq($$select count(*) from public.quizzes where title in ('Tek', 'Başka sınıf')$$, '0',
               'başarısız save_quiz hiçbir şey bırakmaz');
reset role;
-- Admin, öğretmenin quizine başka bir sınıf ekler; öğretmen yine de düzenleyebilir.
insert into public.quiz_classes
  select id, 'BBBBBB' from public.quizzes where title = 'RPC quiz';
set role authenticated;
select set_config('request.jwt.claim.sub', :t1, false);
select test.eq($$select public.save_quiz((select id from public.quizzes where title = 'RPC quiz'),
                  'RPC quiz 2', 'açıklama', '{B1}', false, array[(select id from public.words where english = 'sun'), (select id from public.words where english = 'cat')], '{AAAAAA,BBBBBB}') is not null$$,
               'true', 'öğretmen admin''in eklediği sınıfa dokunmadan quizini düzenler');
select test.eq($$select string_agg(class_code, ',' order by class_code) from public.quiz_classes
                  where quiz_id = (select id from public.quizzes where title = 'RPC quiz 2')$$,
               'AAAAAA,BBBBBB', 'değişmeyen sınıf hedefleri korunur');
select test.eq($$select string_agg(w.english, ',' order by qw.position) from public.quiz_words qw
                  join public.words w on w.id = qw.word_id
                  where quiz_id = (select id from public.quizzes where title = 'RPC quiz 2')$$,
               'sun,cat', 'düzenlemede yeni kelime sırası yazılır');
reset role;

-- ---------------------------------------------------------------------------
-- Admin
-- ---------------------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub', :admin1, false);

select test.eq('select count(*) from public.profiles', '6', 'admin tüm kullanıcıları görür');
select test.eq('select count(*) from public.quiz_results', '4', 'admin tüm sonuçları görür');
select test.ok($$update public.words set level = 'A2' where id = 2$$, 'admin her kelimeyi düzenler');
select test.ok($$insert into public.user_roles values ($$ || quote_literal(:s3) || $$, 'teacher')$$, 'admin rol verir');
select test.ok($$delete from public.user_roles where user_id = $$ || quote_literal(:s3), 'admin rolü geri alır');
select test.denied($$delete from public.user_roles where user_id = auth.uid()$$, 'admin kendi rolünü silemez');
select test.ok($$update public.profiles set class_id = 'BBBBBB' where id = $$ || quote_literal(:s3),
               'admin öğrenciyi sınıfa taşır');
select test.ok($$insert into public.classes (name, teacher_id) values ('8-D', $$ || quote_literal(:t2) || ')',
               'admin öğretmen adına sınıf açar');
select test.denied($$insert into public.classes (name, teacher_id) values ('9-E', $$ || quote_literal(:s2) || ')',
                   'admin öğrenciye sınıf veremez');
select test.ok($$update public.classes set teacher_id = $$ || quote_literal(:t1) || $$ where code = 'BBBBBB'$$,
               'admin sınıfı başka öğretmene verir');
select test.ok($$insert into public.quiz_classes values (3, 'AAAAAA')$$, 'admin her quizi her sınıfa atar');
select test.ok($$delete from public.quizzes where id = 2$$, 'admin quiz siler');
select test.eq('select count(*) from public.quiz_words where quiz_id = 2', '0', 'quiz silinince kelime bağları da silinir');
select test.ok($$delete from public.words where id = 2$$, 'admin kelime siler');
select test.eq('select count(*) from public.quiz_words where word_id = 2', '0', 'kelime silinince quizlerden de çıkar');
reset role;

-- Sınıf silinince öğrenci sınıfsız kalır, eski sonuçlar kalır.
delete from public.quiz_classes where class_code = 'AAAAAA';
delete from public.classes where code = 'AAAAAA';
select test.eq('select coalesce(class_id, ''-'') from public.profiles where id = ' || quote_literal(:s1), '-',
               'sınıf silinince öğrenci sınıfsız kalır');
select test.eq('select count(*) from public.quiz_results where user_id = ' || quote_literal(:s1), '2',
               'sınıf silinince sonuçlar kalır');

-- Google ile gelen kullanıcının adı profile yazılır (60 karakterle sınırlı).
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000d1', 'g@okul.com', '{"full_name": "  Ayşe Yılmaz "}'),
  ('00000000-0000-0000-0000-0000000000d2', 'h@okul.com', jsonb_build_object('name', repeat('x', 80)));
select test.eq($$select display_name from public.profiles where email = 'g@okul.com'$$, 'Ayşe Yılmaz',
               'Google adı profile yazılır');
select test.eq($$select length(display_name) from public.profiles where email = 'h@okul.com'$$, '60',
               'çok uzun ad kısaltılır');

-- Profili silinen kullanıcı: ensure_profile() geri getirir, join_class() da.
delete from public.profiles where email = 'g@okul.com';
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d1', false);
select test.eq('select count(*) from public.profiles where id = auth.uid()', '0', 'profil silinmiş');
select test.ok('select public.ensure_profile()', 'ensure_profile çalışır');
select test.eq('select display_name from public.profiles where id = auth.uid()', 'Ayşe Yılmaz',
               'silinen profil Google adıyla geri gelir');
select test.ok('select public.ensure_profile()', 'ensure_profile ikinci kez de sorunsuz');
reset role;
delete from public.profiles where email = 'g@okul.com';
set role authenticated;
select test.ok($$select public.join_class('bbbbbb')$$, 'profili olmayan öğrenci sınıfa katılır');
select test.eq('select class_id from public.profiles where id = auth.uid()', 'BBBBBB',
               'katılınca profil sınıfla oluşur');
reset role;

-- Öğrenci kendi sınıfının öğretmen adını görür (e-postayı değil).
-- (BBBBBB sınıfı yukarıda t1'e verildi.)
update public.profiles set display_name = 'Mehmet Hoca'
  where id = (select teacher_id from public.classes where code = 'BBBBBB');
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d1', false);
select test.eq('select public.my_class_teacher(''bbbbbb'')', 'Mehmet Hoca', 'öğrenci sınıfının öğretmen adını görür');
select test.eq('select coalesce(public.my_class_teacher(''AAAAAA''), ''-'')', '-',
               'başka sınıfın öğretmen adı alınamaz');
select test.eq('select count(*) from public.profiles where display_name = ''Mehmet Hoca''', '0',
               'öğrenci öğretmenin profilini yine okuyamaz');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d2', false);
select test.eq('select coalesce(public.my_class_teacher(''bbbbbb''), ''-'')', '-', 'sınıfı olmayan için null');
reset role;
update public.profiles set display_name = ''
  where id = (select teacher_id from public.classes where code = 'BBBBBB');
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d1', false);
select test.eq('select coalesce(public.my_class_teacher(''bbbbbb''), ''-'')', '-',
               'öğretmenin adı boşsa null (e-posta sızmaz)');
reset role;

-- ---------------------------------------------------------------------------
-- Özet
-- ---------------------------------------------------------------------------
\set QUIET 0
select count(*) filter (where ok) as gecen, count(*) filter (where not ok) as kalan
  from test.results;
