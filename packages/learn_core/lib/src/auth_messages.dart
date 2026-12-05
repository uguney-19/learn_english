/// Firebase Authentication hata kodunu kullanıcıya gösterilecek Türkçe mesaja çevirir.
String authErrorMessage(String code) => switch (code) {
  'invalid-email' => 'E-posta adresi geçersiz.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'E-posta veya şifre hatalı.',
  'user-disabled' => 'Bu hesap devre dışı bırakılmış.',
  'email-already-in-use' => 'Bu e-posta ile zaten bir hesap var.',
  'weak-password' => 'Şifre en az 6 karakter olmalı.',
  'too-many-requests' =>
    'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.',
  'network-request-failed' => 'İnternet bağlantısı yok gibi görünüyor.',
  'operation-not-allowed' =>
    'E-posta ile giriş Firebase konsolunda etkin değil.',
  _ => 'Bir hata oluştu ($code). Lütfen tekrar deneyin.',
};
