/// Supabase Auth hata kodunu kullanıcıya gösterilecek Türkçe mesaja çevirir.
String authErrorMessage(String code) => switch (code) {
  'email_address_invalid' || 'validation_failed' => 'E-posta adresi geçersiz.',
  'invalid_credentials' => 'E-posta veya şifre hatalı.',
  'email_not_confirmed' =>
    'E-posta adresin henüz onaylanmadı. Gelen kutundaki bağlantıya tıkla.',
  'user_banned' => 'Bu hesap devre dışı bırakılmış.',
  'user_already_exists' ||
  'email_exists' => 'Bu e-posta ile zaten bir hesap var.',
  'weak_password' => kPasswordRule,
  'same_password' => 'Yeni şifre eskisinden farklı olmalı.',
  'over_email_send_rate_limit' =>
    'Çok fazla e-posta gönderildi. Biraz sonra tekrar deneyin.',
  'over_request_rate_limit' =>
    'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.',
  'network' => 'İnternet bağlantısı yok gibi görünüyor.',
  'session_not_found' ||
  'session_expired' ||
  'refresh_token_not_found' => 'Oturumun süresi doldu. Tekrar giriş yap.',
  'signup_disabled' ||
  'email_provider_disabled' => 'Şu anda yeni hesap açılamıyor.',
  _ => 'Bir hata oluştu ($code). Lütfen tekrar deneyin.',
};

/// Supabase projesindeki şifre kuralı (Authentication > Providers > Email).
const kPasswordRule =
    'Şifre en az 8 karakter olmalı; büyük harf, küçük harf ve rakam içermeli.';

/// Şifre kurala uymuyorsa nedenini, uyuyorsa null döner.
String? passwordProblem(String password) {
  if (password.length < 8) return 'Şifre en az 8 karakter olmalı.';
  if (!password.contains(RegExp('[a-z]'))) {
    return 'Şifrede en az bir küçük harf olmalı.';
  }
  if (!password.contains(RegExp('[A-Z]'))) {
    return 'Şifrede en az bir büyük harf olmalı.';
  }
  if (!password.contains(RegExp('[0-9]'))) {
    return 'Şifrede en az bir rakam olmalı.';
  }
  return null;
}
