# Figma → Kod tasarım kuralları (learn_english)

Bu dosya, Figma tasarımlarını (Figma MCP ile) bu projeye aktarırken uyulacak kuralları anlatır.
Figma'dan gelen kod (`get_design_context` çıktısı) **React/Tailwind örneğidir**; bire bir kopyalanmaz,
aşağıdaki Flutter kalıplarına çevrilir.

---

## 1. Tasarım token'ları

Ayrı bir token dosyası ya da dönüştürme sistemi (Style Dictionary vb.) **yok**. Token'lar Dart sabitleri
ve `ThemeData` içinde durur. İki uygulamanın **ayrı** temaları var:

| Uygulama | Dosya | Karakter |
|---|---|---|
| Öğrenci uygulaması (kök) | `lib/theme.dart` | Canlı, renkli, geçişli (gradient), yuvarlak köşeler |
| Yönetim paneli | `admin/lib/theme.dart` | Sade, indigo tohumlu Material 3, çizgili kartlar |

### Renkler — öğrenci uygulaması (`lib/theme.dart`)
```dart
abstract final class AppColors {
  static const violet = Color(0xFF6D4AFF); // ana renk (seed + primary)
  static const pink   = Color(0xFFFF4D8D);
  static const orange = Color(0xFFFF9F1C);
  static const teal   = Color(0xFF14B8A6);
  static const sky    = Color(0xFF0EA5E9);
  static const green  = Color(0xFF22C55E);

  static const brand   = LinearGradient(colors: [violet, pink]);  // başlıklar, giriş
  static const sunrise = LinearGradient(colors: [orange, pink]);
  static const ocean   = LinearGradient(colors: [sky, violet]);

  static Color level(String level);                 // A1 yeşil → C2 pembe
  static LinearGradient levelGradient(String level); // seviye rengi → koyusu
  static Color score(double ratio);                 // ≥0.7 yeşil, ≥0.4 turuncu, altı kırmızı
}
```
- Açık tema zemini: `Color(0xFFF7F5FF)`. Koyu tema `ColorScheme.fromSeed(violet)` ile türetilir.
- **Kural:** Figma'daki bir renk bu paletten birine yakınsa paletteki sabiti kullan; yeni hex yazma.
  Gerçekten yeni bir renk gerekiyorsa önce `AppColors`'a adlandırılmış sabit olarak ekle.

### Renkler — panel (`admin/lib/theme.dart`)
- `ColorScheme.fromSeed(seedColor: Colors.indigo)`; renkler `Theme.of(context).colorScheme` üzerinden alınır.
- Grafik: `ChartColors.of(context)` (açık `0xFF257DE0`, koyu `0xFF338CED`).
- Durum: `ratioStatus(ratio)` → renk **ve** etiket ("İyi/Orta/Zayıf"). Renk tek başına anlam taşımaz.

### Tipografi
- Özel font **yok**; Material 3 varsayılan `textTheme` (Roboto / platform fontu).
- Stiller `Theme.of(context).textTheme.xxx?.copyWith(...)` ile alınır
  (`headlineMedium`, `titleMedium`, `labelLarge`, `bodySmall`...).
- Öğrenci uygulamasında başlıklar kalın: AppBar başlığı `24 / w800`, düğmeler `16 / w700`.
- `fontFamily: 'monospace'` yalnız sınıf kodu gibi kod metinlerinde.

### Boşluk, köşe, gölge
Sabit bir ölçek dosyası yok; kullanılan değerler:

| Öğe | Değer |
|---|---|
| Boşluklar | 4 · 8 · 12 · 16 · 20 · 24 · 32 (`SizedBox`, `EdgeInsets`) |
| Öğrenci kart köşesi | 20 (Card), 24 (`GradientBox`), input 16, düğme `StadiumBorder` |
| Panel kart köşesi | 12, ince `outlineVariant` kenarlık, `elevation: 0` |
| Gölge | Yalnız `GradientBox`: gradient'in ilk rengi %30, blur 18, y 8 |

---

## 2. Bileşen kütüphanesi

Storybook ya da ayrı bir bileşen belgesi yok; her bileşenin üstünde Türkçe `///` açıklaması var.
Hepsi `StatelessWidget` (durumlu olanlar `StatefulWidget`), parametreler `required this.x` ile.

| Yer | Bileşenler |
|---|---|
| `lib/theme.dart` | `GradientBox`, `LevelBadge` |
| `lib/widgets/` | `Flashcard` (3B dönen kart), `WordFilterBar` |
| `admin/lib/widgets/common.dart` | `PageHeader`, `SectionCard`, `StatTile`, `EmptyState`, `RatioBadge`, `asyncState()` |
| `admin/lib/widgets/responsive_grid.dart` | `ResponsiveGrid`, `PageBody` |
| `admin/lib/widgets/charts.dart` | `DailyQuizChart`, `DailySuccessChart`, `HorizontalBars` (fl_chart) |
| `packages/learn_core/lib/widgets.dart` | `GoogleSignInButton` (iki uygulamada ortak) |

Örnek kalıp (`admin/lib/widgets/common.dart`):
```dart
/// Dashboard'daki tek sayı kutusu.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label,
                  required this.value, this.caption});
  ...
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;   // renkler temadan
    final text = Theme.of(context).textTheme;       // yazı stilleri temadan
    return Card(child: Padding(padding: const EdgeInsets.all(20), child: ...));
  }
}
```

**Kurallar**
- Figma'daki bir öğe yukarıdaki bileşenlerden birine karşılık geliyorsa **onu kullan**, yenisini yazma.
- Yeni bileşen: yalnız bir ekranda kullanılıyorsa o ekran dosyasında `_OzelAd` (özel sınıf);
  birden çok ekranda kullanılıyorsa `lib/widgets/` ya da `admin/lib/widgets/` altına; iki uygulamada da
  gerekiyorsa `packages/learn_core/lib/widgets.dart`'a.
- Renk/yazı stili sabit yazma; `Theme.of(context)` ya da `AppColors` kullan.

---

## 3. Çatılar ve kütüphaneler

| Konu | Kullanılan |
|---|---|
| UI çatısı | **Flutter** (Dart SDK `^3.14.2`), Material 3 |
| Material paketi | `material_ui: ^1.1.0` → dosyalarda `import 'package:material_ui/material_ui.dart';` (`package:flutter/material.dart` **değil**) |
| İkonlar | `cupertino_icons` + Material `Icons` |
| Grafik | `fl_chart` (yalnız panel) |
| Arka uç | `supabase_flutter`; ortak kod `packages/learn_core` |
| Yerel ayar | `shared_preferences` (öğrenci) |
| Derleme | `flutter build web --release` (CI: `.github/workflows/deploy.yml`) → Firebase Hosting |

CSS, Tailwind, React **yok**. Figma çıktısındaki Tailwind sınıflarını Flutter karşılıklarına çevir
(`p-4` → `EdgeInsets.all(16)`, `rounded-2xl` → `BorderRadius.circular(16)`, `flex-col gap-2` →
`Column` + `SizedBox(height: 8)`).

---

## 4. Varlıklar (görsel, video)

- `pubspec.yaml` içinde **`assets:` bölümü yok**; uygulama içinde resim/video kullanılmıyor.
  Görsel zenginlik gradient, renk ve ikonlarla sağlanıyor.
- Yalnız platform ikonları var: `web/icons/`, `admin/web/icons/`, `android/.../mipmap-*`,
  `ios/Runner/Assets.xcassets/`.
- CDN yok; web derlemesi Firebase Hosting'den sunuluyor (`firebase.json`: `js/json/html` için `no-cache`).
- **Figma'dan görsel gerekirse:** `assets/images/` klasörü aç, `pubspec.yaml`'a `flutter: assets:` ekle,
  `Image.asset('assets/images/ad.png')` ile kullan. Vektör çizim için önce mevcut ikon/gradient
  çözümünü dene; yeni paket (ör. SVG) eklemeden önce kullanıcıya sor.

---

## 5. İkon sistemi

- Ayrı ikon dosyası yok; **Material `Icons`** doğrudan kullanılıyor (~100 kullanım).
- Adlandırma kalıbı: pasif hâl `_outlined`, seçili hâl dolu ya da `_rounded`.
```dart
const NavigationDestination(
  icon: Icon(Icons.style_outlined),
  selectedIcon: Icon(Icons.style, color: AppColors.violet),
  label: 'Kartlar',
),
```
- Figma'daki ikonu en yakın Material ikonuyla eşleştir; özel ikon gerekiyorsa sor.

---

## 6. Stil yaklaşımı ve duyarlı tasarım

- Stil = `ThemeData` (global) + widget içi `BoxDecoration` / `copyWith`. Global stil `buildStudentTheme()`
  ve `buildTheme()` fonksiyonlarında; her iki uygulama da açık + koyu tema destekler.
- Duyarlı tasarım:

| Yer | Yöntem |
|---|---|
| Öğrenci ekranları | İçerik ortada, `ConstrainedBox(maxWidth: 420–560)` |
| Panel kabuğu (`admin/lib/pages/shell.dart`) | `width >= 1000` → yan `NavigationRail`; daha dar → `AppBar` + `NavigationDrawer` |
| Panel sayfaları | `PageBody` (en fazla 1400px, dar ekranda 16 / geniş 32 kenar boşluğu), `ResponsiveGrid(minItemWidth: ...)` |
| Diğer | `MediaQuery.sizeOf(context).width < 600 / 720` kontrolleri |

---

## 7. Proje yapısı

```
lib/                     Öğrenci uygulaması
  main.dart              Giriş, oturum akışı, alt gezinme (NavigationBar)
  theme.dart             AppColors, tema, GradientBox, LevelBadge
  screens/               Ekranlar (*_screen.dart)
  widgets/               Ekranlar arası ortak parçalar
  quiz/, services/, data/
admin/lib/               Yönetim paneli (Flutter web)
  theme.dart, session.dart, main.dart
  pages/                 Sayfalar (*_page.dart), shell.dart = gezinme kabuğu
  widgets/               common.dart, charts.dart, responsive_grid.dart
packages/learn_core/     Ortak modeller, Supabase servisleri, ortak widget'lar
database/                schema.sql, migrations/, test/
```

---

## Figma'dan ekran aktarırken kontrol listesi
1. Hangi uygulama? (öğrenci → `lib/theme.dart`; panel → `admin/lib/theme.dart`)
2. Renkleri `AppColors` / `colorScheme`'e, yazıları `textTheme`'e eşle.
3. Var olan bileşeni kullan (bölüm 2).
4. İkonları Material `Icons`'a eşle.
5. Arayüz metinleri **Türkçe**.
6. `material_ui` import'unu kullan.
7. `flutter analyze` ve `flutter test` (ilgili dizinde) çalıştır; ekran görüntüsü alıp kullanıcıya göster.
