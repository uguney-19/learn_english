/// Supabase projesinin adresi ve herkese açık (publishable) anahtarı.
/// Bu anahtar istemcide bulunmak üzere tasarlanmıştır; veriyi satır düzeyi
/// güvenlik (RLS) kuralları korur. Başka projeye bağlanmak için
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...`.
const kSupabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://vrfyrojxelywlqkqlwna.supabase.co',
);
const kSupabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable__UzmHXBrJ6PqrqwjsyLhZg_ft1_ocE5',
);
