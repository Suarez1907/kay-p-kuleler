#!/usr/bin/env bash
# Taslak GitHub sürümünün APK/AAB dosyalarını yükleme anahtarıyla yeniden imzalar, doğrular ve yayınlar.
# CI'da KK_UPLOAD_* secret'ları yoksa sürüm taslak (hata ayıklama imzalı) oluşturulur; bu betik onu tamamlar.
#
# kullanım: tools/resign_release.sh v3.7.0
# ortam:    KK_KEYSTORE   yükleme anahtarı (.jks)          (zorunlu)
#           KK_KS_PASS    anahtar deposu parolası          (zorunlu)
#           KK_KEY_ALIAS  takma ad (varsayılan kayipkuleler-upload)
#           BUILD_TOOLS   zipalign + lib/apksigner.jar içeren Android build-tools klasörü (35+)
#           REPO          owner/repo (varsayılan Suarez1907/kay-p-kuleler)
#           NO_PUBLISH=1  yalnızca imzala ve doğrula, yükleme/yayın yapma
set -euo pipefail
TAG="${1:?sürüm etiketi gerekli, ör. v3.7.0}"
REPO="${REPO:-Suarez1907/kay-p-kuleler}"
: "${KK_KEYSTORE:?KK_KEYSTORE gerekli}" "${KK_KS_PASS:?KK_KS_PASS gerekli}" "${BUILD_TOOLS:?BUILD_TOOLS gerekli}"
ALIAS="${KK_KEY_ALIAS:-kayipkuleler-upload}"
HERE="$(cd "$(dirname "$0")" && pwd)"
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT

REL=$(gh api "repos/$REPO/releases?per_page=30" --jq ".[] | select(.tag_name==\"$TAG\") | .id" | head -1)
[ -n "$REL" ] || { echo "HATA: $TAG sürümü bulunamadı"; exit 1; }
gh api "repos/$REPO/releases/$REL" --jq '.assets[] | "\(.id) \(.name)"' > "$W/assets.txt"
APK_NAME=$(awk '$2 ~ /\.apk$/ {print $2}' "$W/assets.txt")
AAB_NAME=$(awk '$2 ~ /\.aab$/ {print $2}' "$W/assets.txt")
[ -n "$APK_NAME" ] && [ -n "$AAB_NAME" ] || { echo "HATA: sürümde APK ve AAB yok"; cat "$W/assets.txt"; exit 1; }
while read -r id name; do
  gh api -H "Accept: application/octet-stream" "repos/$REPO/releases/assets/$id" > "$W/in_$name"
done < "$W/assets.txt"
echo "indirildi: $APK_NAME, $AAB_NAME"

PASSF="$W/pass"; printf '%s' "$KK_KS_PASS" > "$PASSF"
mkdir -p "$W/out"

# APK: 16 KB yerel kütüphane hizalaması (-P 16) + v2/v3 imza (eski imza yerine geçer; minSdk ≥ 24 olduğundan v1 gerekmez)
"$BUILD_TOOLS/zipalign" -f -P 16 4 "$W/in_$APK_NAME" "$W/aligned.apk"
java -jar "$BUILD_TOOLS/lib/apksigner.jar" sign --ks "$KK_KEYSTORE" --ks-key-alias "$ALIAS" \
  --ks-pass "file:$PASSF" --out "$W/out/$APK_NAME" "$W/aligned.apk"
java -jar "$BUILD_TOOLS/lib/apksigner.jar" verify --print-certs "$W/out/$APK_NAME" | grep -E "SHA-256|Signer #"

# AAB: hata ayıklama imzası silinir, jarsigner ile yükleme anahtarıyla imzalanır
cp "$W/in_$AAB_NAME" "$W/out/$AAB_NAME"
zip -q -d "$W/out/$AAB_NAME" 'META-INF/*.SF' 'META-INF/*.RSA' 'META-INF/*.EC' 'META-INF/*.DSA' 'META-INF/MANIFEST.MF' 2>/dev/null || true
jarsigner -keystore "$KK_KEYSTORE" -storepass:file "$PASSF" -keypass:file "$PASSF" \
  -sigalg SHA256withRSA -digestalg SHA-256 "$W/out/$AAB_NAME" "$ALIAS" > /dev/null
jarsigner -verify "$W/out/$AAB_NAME" | tail -1

python3 "$HERE/check_play_compliance.py" "$W/out/$APK_NAME" "$W/out/$AAB_NAME"

if [ "${NO_PUBLISH:-}" = "1" ]; then
  mkdir -p dist && cp "$W/out/"* dist/ && echo "imzalı dosyalar dist/ altında (yayınlanmadı)"
  exit 0
fi

while read -r id name; do
  gh api -X DELETE "repos/$REPO/releases/assets/$id" > /dev/null
done < "$W/assets.txt"
for f in "$APK_NAME" "$AAB_NAME"; do
  gh api -X POST "https://uploads.github.com/repos/$REPO/releases/$REL/assets?name=$f" \
    -H "Content-Type: application/octet-stream" --input "$W/out/$f" --jq '.name + " yüklendi (" + (.size|tostring) + " bayt)"'
done
gh api -X PATCH "repos/$REPO/releases/$REL" -F draft=false --jq '"yayınlandı: " + .html_url'
