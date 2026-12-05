#!/usr/bin/env bash
# Flutter web derlemesindeki uygulama kodunun adresine sürüm ekler:
#   flutter_bootstrap.js -> flutter_bootstrap.js?v=SÜRÜM, main.dart.js -> main.dart.js?v=SÜRÜM
# Böylece tarayıcı her yayında yeni kodu indirir; eski kopya kullanılamaz.
# Kullanım: tool/cache_bust.sh <build/web klasörü> <sürüm>
set -euo pipefail
dir="$1"; ver="$2"

grep -q 'src="flutter_bootstrap.js"' "$dir/index.html" \
  || { echo "index.html: flutter_bootstrap.js etiketi bulunamadı" >&2; exit 1; }
grep -q '"mainJsPath":"main.dart.js"' "$dir/flutter_bootstrap.js" \
  || { echo "flutter_bootstrap.js: mainJsPath bulunamadı" >&2; exit 1; }

sed -i "s#src=\"flutter_bootstrap.js\"#src=\"flutter_bootstrap.js?v=$ver\"#" "$dir/index.html"
sed -i "s#\"mainJsPath\":\"main.dart.js\"#\"mainJsPath\":\"main.dart.js?v=$ver\"#" "$dir/flutter_bootstrap.js"
echo "$dir: sürüm $ver eklendi"
