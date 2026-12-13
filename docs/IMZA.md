# İmza anahtarı

Eski anahtar (`android/keystore/kayipkuleler.jks`, parolası `kayipkuleler`) herkese açık depodaydı; **ele geçmiş sayılır**
ve artık hiçbir derlemede kullanılmaz. Dosya ana daldan silindi (git geçmişinde ve `arsiv/eski-surumler` dalında durur;
gizli olmadığı için geçmişi temizlemek bir şey kazandırmaz). Google Play'e hiçbir zaman bu anahtar verilmemelidir.

## Yeni yükleme anahtarı (GitHub Secrets)

Derleme anahtarı depodan değil, deponun gizli değişkenlerinden alır. *Settings → Secrets and variables → Actions →
New repository secret* ile üç değer eklenir:

| Secret | Değer |
|---|---|
| `KK_UPLOAD_KEYSTORE_B64` | `kayipkuleler-upload.jks` dosyasının base64 hali (tek satır) |
| `KK_UPLOAD_KEYSTORE_PASS` | anahtar deposu ve anahtar parolası (aynı) |
| `KK_UPLOAD_KEY_ALIAS` | `kayipkuleler-upload` |

* `main`'e push ya da `release_tag` ile yayın, bu değerler yoksa sürümü **taslak** olarak oluşturur (hata ayıklama
  imzalı dosyalar herkese açık olmaz). Taslak, yükleme anahtarının bulunduğu makinede yeniden imzalanıp yayınlanır:
  ```bash
  KK_KEYSTORE=kayipkuleler-upload.jks KK_KS_PASS='…' BUILD_TOOLS=~/android-sdk/build-tools/35.0.1 \
    tools/resign_release.sh v3.7.0
  ```
  Betik APK'yı 16 KB hizalar ve v2/v3 ile, AAB'yi jarsigner ile imzalar; sertifikayı ve Play uyumluluğunu denetleyip
  eski dosyaları değiştirir ve sürümü yayınlar. Secrets eklendiğinde bu adım gerekmez, CI doğrudan imzalar.
* PR derlemeleri değerler yoksa hata ayıklama anahtarıyla imzalanır ve yayınlanmaz.
* Anahtar dosyasını ve parolayı depo dışında (parola yöneticisi + çevrimdışı yedek) sakla. Secrets'a yazılan değer
  GitHub'dan geri okunamaz.

Yeni bir anahtar gerekirse:
```bash
keytool -genkeypair -keystore kayipkuleler-upload.jks -storetype PKCS12 -alias kayipkuleler-upload \
  -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Kayip Kuleler"
base64 -w0 kayipkuleler-upload.jks    # → KK_UPLOAD_KEYSTORE_B64
```

## Google Play

Uygulamayı Play Console'da oluştururken **Play App Signing** seçilir ve uygulama imzalama anahtarını **Google üretir**.
Bu yeni anahtar yalnızca **yükleme anahtarı** olur: kaybolursa Play desteğinden sıfırlanabilir.

## Oyunculara geçiş notu

Yeni anahtarla imzalanan ilk sürüm (v3.7.0), eski anahtarla imzalanmış APK'nın **üstüne kurulamaz**; Android imza
uyuşmazlığı nedeniyle güncellemeyi reddeder. Bir kerelik geçiş:

1. Eski sürümde *Ayarlar → İlerleme yedeği → Kopyala* ile `KK1:` kodunu al (bir yere yapıştırıp sakla).
2. Eski uygulamayı kaldır, yeni APK'yı kur.
3. *Ayarlar → İlerleme yedeği → Yapıştır* ile kodu geri yükle.

Play sürümü de Google'ın anahtarıyla imzalanacağı için GitHub APK'sının üstüne kurulamaz; Play'e geçen oyuncular aynı
adımları bir kez daha izler.
