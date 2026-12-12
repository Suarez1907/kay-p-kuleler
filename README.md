# Kayıp Kuleler — 3B Programlama Bulmacası (Android)

[![Android](../../actions/workflows/godot-program-android.yml/badge.svg)](../../actions/workflows/godot-program-android.yml)
[![Testler](../../actions/workflows/tests.yml/badge.svg)](../../actions/workflows/tests.yml)

Küçük robot **Robo**'yu doğrudan yönetmezsin: ona komut bloklarından bir **program** yazarsın — İleri, Dön, Zıpla, Kullan,
fonksiyonlar, döngüler ve koşullar. Her kule bir elektronik devre: diyot, kondansatör, röle, direnç ve mantık kapılarını
kullanarak Robo'yu hedef kristale ulaştırırsın. Her çözülen seviye bir **bilgisayar parçası** kazandırır; 100 seviyenin
sonunda kendi bilgisayarını parça parça toplamış olursun.

<p align="center">
  <img src="screenshots/v2-p_title.png" width="200" alt="Başlık">
  <img src="screenshots/v2-p_levels.png" width="200" alt="Seviye haritası">
  <img src="screenshots/v2-p_l25.png" width="200" alt="Oyun ekranı (dikey)">
</p>

* **Sürüm:** v3.7.0 — `godot-program/` (Godot 4.8 beta 4, Mobile/Vulkan renderer, GDScript)
* **İndir:** [Releases › son sürüm](../../releases/latest) (`KayipKuleler-<sürüm>.apk`; Google Play için `.aab`)
* **Tanıtım ve gizlilik politikası:** https://suarez1907.github.io/kay-p-kuleler/ ·
  [gizlilik.html](https://suarez1907.github.io/kay-p-kuleler/gizlilik.html)
* **Dil:** Türkçe ve İngilizce (Ayarlar › Dil; ilk açılışta telefonun diline göre seçilir)

---

## Nasıl oynanır?

1. **Programı yaz.** Alttaki paletten bloklara dokun ya da sürükleyip bırak; bloğa basılı tutunca çıkan çubuktan taşı,
   koşul ver ya da sil.
2. **▶ Çalıştır.** Robo programı blok blok çalıştırır; çalışan blok parlar, koşulu tutmayan bloklar soluklaşır.
   **⏭ Tek adım** ile hata ayıkla, **1× / 2× / 4×** ile hızlandır, **■** ile başa sar.
3. **Yıldızlar** programın kısalığına göre: blok sayısı ≤ par ise 3 yıldız.

| Blok | Ne yapar |
|---|---|
| ⬆ İleri | Baktığı yöne bir kare yürür; merdivenleri kendiliğinden çıkar/iner |
| ↰ / ↱ Dön | Olduğu yerde 90° döner |
| ⤴ Zıpla | Bir kat yüksek bloğa çıkar ya da bir kat aşağı atlar |
| F1 / F2 | Fonksiyon çağrısı; kendini çağıran fonksiyon döngü olur |
| Koşullar | **önü açıksa**, **önü kapalıysa**, röleli seviyelerde **akım varsa** |

Kampanya 100 seviye, faz faz yeni mekanik: hareket ve F1, diyot, kondansatör, röle OR, röle AND + klon, direnç
zamanlaması ve birleşik final. Her seviye `tools/level_database_builder.gd` ile oyunun kendi motorunda çözülerek üretilir;
çözümsüz seviye ya da tutmayan par değeri CI'ı durdurur.

**Diğer modlar:** günlük bulmaca ve seri sayacı, Kule Atölyesi (seviye editörü, `KKL1:` kule kodu ve QR kodu),
Hata Avı, 18 başarım, Robo koleksiyonu, fotoğraf modu, Bilgisayarım (montaj atölyesi), erişilebilirlik (renk körü paleti,
büyük yazı, komutları sesli okuma).

## Kayıt ve yedek

* İlerleme `user://ilerleme.json` içinde. Her kayıt önce geçici dosyaya yazılıp doğrulanır, sonra yerine konur; bir önceki
  kayıt `ilerleme.json.bak` olarak durur. Ana dosya bozulursa oyun yedekten açılır.
* Android otomatik yedeği açık (`allowBackup`): telefon değişince ilerleme Google yedeğinden geri gelir.
* Ayarlar › *İlerleme yedeği*: `KK1:` kodu. Başka telefona ya da imzası farklı bir sürüme geçerken kullanılır.

## Derleme ve yayın

* **CI:** `.github/workflows/godot-program-android.yml`. Testler (yorumlayıcı, 100 seviye, sahne, his, parçalar, varlıklar,
  özellikler, okunabilirlik, sinematik, performans, düzen, 1080×2400 arayüz denetimi) → APK → **AAB (zorunlu)** →
  `tools/check_play_compliance.py` (hedef API 36, izinler, debuggable, 64 bit, 16 KB sayfa hizalaması, AAB taban modülü
  < 200 MB). Bir adım başarısızsa derleme kırmızıdır.
* **Sürüm:** `godot-program/project.godot` içindeki `config/version` `main`'e birleşince yayın oluşur. Sürüm kodu sürüm
  adından türetilir (`tools/version_code.py`: 3.7.0 → 3070000); yerel ve CI derlemesi aynı kodu verir.
* **İmza:** depoda anahtar ya da parola yoktur. Yükleme anahtarı GitHub Secrets'ta durur
  (`KK_UPLOAD_KEYSTORE_B64`, `KK_UPLOAD_KEYSTORE_PASS`, `KK_UPLOAD_KEY_ALIAS`). Kurulum: [docs/IMZA.md](docs/IMZA.md).
* **Yerel:** `GODOT=… tools/godot-android-export.sh dist/KK.apk release` ve `tools/godot-android-aab.sh dist/KK.aab`
  (`RELEASE_KEYSTORE`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASS` ortam değişkenleriyle).
* **Işık haritaları:** `tools/bake_lightmaps.sh all` 100 seviye + atölyeyi fırınlar ve `data/baked_sigs.json` imzalarını
  yazar. Seviye tanımı değişip imzası tutmayan bir sahne kalırsa `tests/run_assets.gd` CI'ı durdurur.
* **Google Play:** [docs/GOOGLE_PLAY.md](docs/GOOGLE_PLAY.md) · mağaza metni: [docs/MAGAZA_METNI.md](docs/MAGAZA_METNI.md).

## Klasörler

```
godot-program/   Ana oyun (Godot 4.8): scripts/{main,logic,program,nova}.gd, scripts/game/ (kayıt, QR, dil),
                 data/levels_100.json, scenes/baked_levels/ (fırınlanmış ışık haritaları), locale/ (çeviriler)
tools/           Seviye üretici, Blender varlık/sahne üreticileri, dışa aktarma ve Play uyumluluk betikleri
site/            GitHub Pages tanıtım sayfası (gizlilik politikası web/gizlilik.html'den yayınlanır)
web/             Eski tarayıcı kampanyası (Three.js) — uygulamadaki devre kampanyasıyla aynı değildir
docs/            Google Play, imza, mağaza metni, tasarım denetimi
```

Eski WebView Android sürümü (`android/`, v1.x) ve klasik Godot 4.3 sürümü (`godot/`) `arsiv/eski-surumler` dalında
saklanır; ana dalda yalnızca güncel oyun durur.

## Bilinen sınırlamalar

* Motor Godot 4.8 **beta 4**; 4.8 kararlı sürümü çıkınca geçilecek (`GODOT_STATUS` iş akışında tek satır).
* Hedef cihazlar üst ve orta seviye telefonlar; gerçek bir orta seviye cihazda (4 GB RAM, Mali-G57 sınıfı) ölçüm bekliyor.
