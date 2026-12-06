-- Supabase SQL Editor'de bir kez çalıştırın: save_quiz fonksiyonu ve canlı güncelleme yayını.
-- (database/schema.sql'in ilgili bölümleriyle aynıdır.)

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
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table
      public.words, public.quizzes, public.quiz_words, public.quiz_classes,
      public.classes, public.profiles, public.user_roles, public.quiz_results;
  end if;
end $$;
