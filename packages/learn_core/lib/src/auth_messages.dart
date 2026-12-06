/// Supabase Auth hata kodunu kullanıcıya gösterilecek Türkçe mesaja çevirir.
String authErrorMessage(String code) => switch (code) {
  'provider_disabled' || 'validation_failed' =>
    'Google ile giriş henüz açılmamış. Yöneticiye haber verin.',
  'user_banned' => 'Bu hesap devre dışı bırakılmış.',
  'over_request_rate_limit' =>
    'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.',
  'network' => 'İnternet bağlantısı yok gibi görünüyor.',
  'session_not_found' ||
  'session_expired' ||
  'refresh_token_not_found' => 'Oturumun süresi doldu. Tekrar giriş yap.',
  'signup_disabled' => 'Şu anda yeni hesap açılamıyor.',
  _ => 'Bir hata oluştu ($code). Lütfen tekrar deneyin.',
};
