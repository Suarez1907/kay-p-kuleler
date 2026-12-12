# Google Play hazırlığı

| Gereksinim | Durum |
|---|---|
| Android App Bundle (.aab) | CI'da `tools/godot-android-aab.sh` (Gradle, hedef SDK 36, min SDK 24) ile üretilir, sürümde APK'nın yanına eklenir. Adım **zorunlu**: AAB üretilmezse derleme kırmızıdır. Taban modül < 200 MB denetlenir (150 MB üstü uyarı). |
| Hedef API | AAB ön ayarı `target_sdk=36` (Play: yeni uygulama ve güncellemeler 31 Ağustos 2026 — uzatmayla 1 Kasım 2026 — sonrası API 36). APK da Godot 4.8 varsayılanıyla API 36 hedefler. |
| 64 bit | APK artık yalnızca arm64-v8a (32 bit armeabi-v7a çıkarıldı, ~25 MB küçüldü). AAB her iki mimariyi de içerir; Play cihaza uygun olanı dağıtır. |
| İmza | Gizli yükleme anahtarı GitHub Secrets'ta ([IMZA.md](IMZA.md)); Play App Signing ile uygulama imzalama anahtarını Google üretir. Eski depo anahtarı ele geçmiş sayılır, kullanılmaz. |
| Gizlilik politikası | https://suarez1907.github.io/kay-p-kuleler/gizlilik.html (`.github/workflows/pages.yml` ile `web/gizlilik.html` yayınlanır). Play Console'a bu adres girilir. |
| İzinler | Yalnızca `VIBRATE` (titreşim). Fotoğraflar Android 11+ kapsamlı depolamada izinsiz olarak Resimler/KayipKuleler'e yazılır. |
| Yedek | `allowBackup=true`: ilerleme Android otomatik yedeğiyle telefon değişince geri gelir (veri hassas değil). |
| 16 KB sayfa | Godot 4.8 kütüphaneleri 16 KB hizalı; `check_play_compliance.py` her .so'yu denetler. |
| Sürüm kodu | Sürüm adından (`tools/version_code.py`, 3.7.0 → 3070000): yerel ve CI aynı, eski 2000+n kodlarından büyük. |
| Mağaza görselleri | `store/feature_graphic.png` (1024×500), yatay `store/screenshots/*.png` (1920×1080) ve dikey telefon görüntüleri `store/screenshots/phone/*.png` (1080×2400). |
| Mağaza metni | [MAGAZA_METNI.md](MAGAZA_METNI.md) — başka oyunların adı geçmez. |
| Hedef kitle | Önerilen: **13 yaş ve üzeri** (Aileler politikasına girmez). 13 yaş altını da hedeflemek istenirse Aileler politikası formu doldurulur; uygulama veri toplamadığı ve reklam içermediği için engel yok. |
| Uygulama simgesi | `art/icon-4096.png` → `tools/make_icons.py` (512 px mağaza simgesi `store/icon-512.png`). |
| İçerik derecelendirmesi | Şiddet/satın alma/reklam yok; anket "Herkes" sonucunu verir. |

## Gönderim öncesi denetim (`tools/check_play_compliance.py`)

[mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance) kural setinin bu projeye uyan Android
kuralları, derlenmiş APK/AAB manifestine uygulanır (o betik Gradle kaynak dosyası arar; Godot bunları dışa aktarımda
ürettiği için doğrudan çıktı okunur). CI her sürümde çalıştırır; kritik bulguda iş kırmızıya döner.

| Kural | Durum (v3.7.0) |
|---|---|
| GOOGLE-TARGET-API (≥ 36) | APK 36 ✓ · AAB 35 ✗ → AAB betiği 36'ya çekildi |
| ANDROID-DEBUGGABLE-RELEASE | ✓ |
| ANDROID-BACKUP | allowBackup=true (bilgi) |
| VIBRATE izni | ✓ |
| 16 KB sayfa hizalaması | ✓ |
| AAB taban modülü < 200 MB | ✓ |
| Hassas izinler (SMS, konum, kişiler, AD_ID, tüm dosyalar, medya…) | hiçbiri istenmiyor ✓ |
| 64 bit | arm64-v8a ✓ |

Elle yapılacaklar (tarama bunları göremez):
* **Veri Güvenliği formu:** veri toplanmıyor, paylaşılmıyor (analitik / reklam SDK'sı yok). Fotoğraf modu kareleri
  yalnızca cihaza yazılır.
* **Gizlilik politikası URL'si:** https://suarez1907.github.io/kay-p-kuleler/gizlilik.html
* **İçerik derecelendirmesi (IARC):** şiddet / satın alma / reklam yok.
* **Yeni kişisel geliştirici hesabı:** üretime çıkmadan önce en az **12 testçi ile 14 gün kesintisiz kapalı test**.
* **1 Şubat 2027:** AB/Birleşik Krallık için her hesapta "tüccar / tüccar değil" beyanı.


## Kapalı test sırasında

* **İlk 10 dakika geri bildirimi:** analiz SDK'sı eklenmez. Testçilere [TEST_FORMU.md](TEST_FORMU.md)'deki soruları
  (ör. Google Formlar'a kopyalanarak) gönder.
* **Orta seviye telefon:** Ayarlar → *Performans göstergesi* açılıp 5 dakika oynanır; FPS, GPU süresi ve ekran
  görüntüsü forma eklenir.
