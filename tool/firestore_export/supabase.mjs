// Dönüştürülmüş satırları tek bir işlemde (transaction) Supabase'e yazar.

// Çok satırlı INSERT; Postgres'in 65535 parametre sınırı için parçalara böler.
async function insert(client, table, columns, rows, toValues, suffix = '') {
  const per = Math.max(1, Math.floor(60000 / columns.length));
  for (let i = 0; i < rows.length; i += per) {
    const chunk = rows.slice(i, i + per);
    const params = [];
    const tuples = chunk.map((row) => {
      const values = toValues(row);
      return '(' + values.map((v) => (params.push(v), '$' + params.length)).join(', ') + ')';
    });
    await client.query(
      `insert into ${table} (${columns.join(', ')}) ${suffix.includes('overriding') ? 'overriding system value' : ''} values ${tuples.join(', ')}`,
      params,
    );
  }
}

export async function writeRows(client, rows) {
  await client.query('begin');
  try {
    // Hedef boş olmalı: aktarım bir kez, boş projeye yapılır.
    const { rows: [c] } = await client.query(
      `select (select count(*) from auth.users) as users,
              (select count(*) from public.words) as words,
              (select count(*) from public.quizzes) as quizzes`,
    );
    if (Number(c.users) + Number(c.words) + Number(c.quizzes) > 0) {
      throw new Error(`Supabase boş değil (kullanıcı ${c.users}, kelime ${c.words}, quiz ${c.quizzes}); aktarım durduruldu.`);
    }

    // Bu iki tetikleyici sonucun sınıfını/zamanını ve sınıf sınırını uygulamaya
    // göre ayarlar; eski verinin olduğu gibi aktarılması için işlem boyunca kapalı.
    await client.query('alter table public.quiz_results disable trigger quiz_results_fill');
    await client.query('alter table public.quiz_classes disable trigger quiz_classes_limit');

    // Kullanıcılar: şifresiz; uygulama Supabase'e geçince "Şifremi unuttum" ile belirlenir.
    await insert(client, 'auth.users',
      ['id', 'instance_id', 'aud', 'role', 'email', 'email_confirmed_at', 'raw_app_meta_data',
       'raw_user_meta_data', 'created_at', 'updated_at', 'last_sign_in_at', 'banned_until',
       'confirmation_token', 'recovery_token', 'email_change_token_new', 'email_change'],
      rows.users,
      (u) => [u.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        u.email, u.createdAt,
        JSON.stringify({ provider: 'email', providers: ['email'], firebase_uid: u.firebaseUid }),
        '{}', u.createdAt, u.createdAt, u.lastSignInAt, u.disabled ? 'infinity' : null,
        '', '', '', '']);
    await insert(client, 'auth.identities',
      ['provider_id', 'user_id', 'identity_data', 'provider', 'created_at', 'updated_at', 'last_sign_in_at'],
      rows.users,
      (u) => [u.id, u.id,
        JSON.stringify({ sub: u.id, email: u.email, email_verified: true, phone_verified: false }),
        'email', u.createdAt, u.createdAt, u.lastSignInAt]);
    // Profiller yeni kullanıcı tetikleyicisiyle açıldı.

    await insert(client, 'public.user_roles', ['user_id', 'role'], rows.roles,
      (r) => [r.userId, r.role]);
    await insert(client, 'public.classes', ['code', 'name', 'teacher_id', 'created_at'], rows.classes,
      (c) => [c.code, c.name, c.teacherId, c.createdAt]);
    for (const p of rows.profiles) {
      await client.query(
        'update public.profiles set display_name = $2, class_id = $3, created_at = $4 where id = $1',
        [p.id, p.displayName, p.classId, p.createdAt]);
    }

    await insert(client, 'public.words',
      ['id', 'english', 'turkish', 'example', 'category', 'level', 'created_by', 'created_at', 'updated_at'],
      rows.words,
      (w) => [w.id, w.english, w.turkish, w.example, w.category, w.level, w.createdBy, w.createdAt, w.createdAt],
      'overriding');
    await insert(client, 'public.quizzes',
      ['id', 'title', 'description', 'levels', 'published', 'created_by', 'created_at', 'updated_at'],
      rows.quizzes,
      (q) => [q.id, q.title, q.description, q.levels, q.published, q.createdBy, q.createdAt, q.createdAt],
      'overriding');
    // Kimlikleri elle verdik; sonraki eklemeler kaldığı yerden devam etsin.
    await client.query(`select setval(pg_get_serial_sequence('public.words', 'id'), coalesce(max(id), 0) + 1, false) from public.words`);
    await client.query(`select setval(pg_get_serial_sequence('public.quizzes', 'id'), coalesce(max(id), 0) + 1, false) from public.quizzes`);

    await insert(client, 'public.quiz_words', ['quiz_id', 'word_id', 'position'], rows.quizWords,
      (x) => [x.quizId, x.wordId, x.position]);
    await insert(client, 'public.quiz_classes', ['quiz_id', 'class_code'], rows.quizClasses,
      (x) => [x.quizId, x.classCode]);
    await insert(client, 'public.quiz_results',
      ['user_id', 'quiz_id', 'quiz_title', 'class_code', 'score', 'total', 'wrong_words', 'created_at'],
      rows.results,
      (r) => [r.userId, r.quizId, r.quizTitle, r.classCode, r.score, r.total, r.wrongWords, r.createdAt]);

    await client.query('alter table public.quiz_results enable trigger quiz_results_fill');
    await client.query('alter table public.quiz_classes enable trigger quiz_classes_limit');
    await client.query('commit');
  } catch (e) {
    await client.query('rollback');
    throw e;
  }
}
