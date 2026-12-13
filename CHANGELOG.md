# Sürüm Notları

## v3.7.0
- **Işık haritaları yeniden fırınlandı:** 100 seviye + atölye güncel seviye tanımlarıyla; ASTC HDR sıkıştırma ve 0.75 doku yoğunluğu ile toplam ~1 GB → 35 MB. Eski (imzası tutmayan) fırın sahneleri artık CI'da yakalanır (`tests/run_assets.gd`).
- **İmza:** yükleme anahtarı GitHub Secrets'tan okunur, açık parola depodan kaldırıldı. Yeni anahtar nedeniyle bu sürüm bir kez kaldırıp yeniden kurmayı gerektirir; ilerleme KK1 yedek koduyla taşınır (`docs/IMZA.md`).
- **CI:** AAB adımı zorunlu; uyumluluk betiği 16 KB sayfa hizalamasını ve AAB taban modül boyutunu denetler; sürüm kodu `tools/version_code.py` ile sürüm adından türetilir.
- **Kayıt:** geçici dosya + doğrulama + `.bak` yedeği; bozuk kayıtta yedekten geri yükleme; KK1 içe aktarmada tür denetimi. Kayıt kodu `scripts/game/save_io.gd`'ye taşındı.
- **İngilizce dil desteği:** Ayarlar › DİL; ilk açılışta telefon diline göre seçilir.
- **QR paylaşım:** Atölye › Kulelerim'de her kule için QR kodu.
- **Fotoğraf modu:** fotoğraflar Resimler/KayipKuleler klasörüne; AÇ düğmesiyle paylaşım.
- Titreşim izni, Android yedekleme açık, gizlilik sayfası GitHub Pages'te.
- Godot 4.8 kararlı sürümüne geçildi. Eski `android/` ve `godot/` sürümleri `arsiv/eski-surumler` dalına taşındı.

## v3.6.0
- Play (OYNA / ÇALIŞTIR) basıldığında oluşan ~1 dakikalık donma giderildi:
  - `data/baked_sigs.json` ile imzası eski 99 fırınlanmış sahnenin gereksiz `.exr` / `.tscn` yüklemesi ve yeniden kurulup çöpe atılması engellendi.
  - `PerfGovernor` Vulkan shader/pipeline ön-ısıtması gerçek hedef MSAA modu, 2K PBR materyaller, özel `.gdshader` dosyaları (`chapter_block`, `pcb`, `walk_cap`, `component`, `robot_face`, `glow_overlay`), `GPUParticles3D` ve `ReflectionProbe` ile genişletildi; kare başına 8 ms zaman bütçesiyle açılış akıcı hale getirildi.
  - `ComponentFactory` hücre başına 2K PBR malzeme kopyalamayı bırakıp paylaşılan malzeme RID'si kullanır; yalnızca parlayan hücre isteğe bağlı kopyalanır.
- Dimensity 9500 / ARM Mali-G1 Ultra (TBDR) ve konsol kalitesi optimizasyonları:
  - `project.godot`: Vulkan mobil sürücü ve Zstd shader önbelleği açık; varsayılan 8x MSAA yerine 2x TBDR MSAA, 2048 px gölge atlası, orta seviye yumuşak gölge filtresi.
  - `VisualFX.motes` ve `Weather.place` parçacık ön-işleme takılmaları ve güneşli bölümlerde gizli yağmur/kar parçacıklarının çalışması düzeltildi.
  - `sky.gdshader` ve `StudioLighting` radyans boyutu konsol görünümü korunarak mobil GPU'ya göre dengelendi.
  - `Program.Runner.next`, `view_dots`, `trail` ve `_ui_mode_changed` içindeki gereksiz kare/UI tahsisleri temizlendi; `AssetLoader.enhance_materials` eksik `PBR_MAP` anahtarı koruması eklendi.

## v3.5.0
- 100 devre seviyesi baştan kurgulandı: faz faz hareket/F1, diyot, kondansatör, röle OR, röle AND+klon, direnç zamanlaması ve birleşik final. Parça sırası ve kayıt anahtarları aynı.
- `par_commands` artık yuva sınırına sığan en kısa çözüm. Doğrulayıcı başlangıç/hedef, röle→köprü bağı, ipucu çözümü ve parı denetler; tutmazsa CI durur.

## v3.4.0
- Kamera artık 90° kilitlenmez: parmak veya fare ile 360°'nin herhangi bir açısına serbest yörünge, bırakınca sönen atalet, tekerlek / izleme dörtgeni / iki parmak yakınlaştırma. Sıfırlama düğmesi varsayılan kadraja döner.
- Hayalet blok ve göz yanılması geçitleri en yakın yasal 90° bakışta değerlendirilir. Çakışan hayalet açısında kamera yavaşça son yasal açıya döner; diğer seviyelerde açı serbest kalır. Yükseliş sabit izometriktir.
- Röle AND/OR giriş ışığı ve sayacı, kondansatör fırlatma oku, direnç bekleme yazısı. Engel yuvası vurgusu, kademeli ipucu sapması, par verimliliği, Bilgisayarım faz kadrajı.
- Parlama eşiği odak noktalarına çekildi, vinyet hafifletildi, röle/kondansatör titreşimi ve ses tekrarları kısaldı. Atalet durunca boşta 30 FPS korunur.

## v3.3.1
- Isınma/donma düzeltmesi: varsayılan 60 FPS sınırı, boşta 30 FPS, termal kısma koruması (45 FPS), Ayarlar'dan isteğe bağlı 120 FPS.
- VRAM sıkıştırma telefona ulaştı: `.import` dosyaları depoya eklendi (2K dokular ETC2/ASTC + mipmap, ışık haritaları ASTC HDR).
- CI: Godot içe aktarma önbelleği (`.godot/imported`) eklendi; temiz içe aktarma ~1 saat sürüyordu, sonraki derlemeler yalnızca değişeni işler.
- Masaüstü S3TC/BPTC içe aktarması kapatıldı; yalnızca telefonun kullandığı ETC2/ASTC üretilir.

## v3.3.0
- 100 seviyenin fırınlanmış ışık haritaları + kalite korunarak FPS optimizasyonu.

## v3.2.0
- 2K PBR + 2K HDRI + LightmapGI fırınlanmış seviyeler.

## v3.1.0
- Okunabilir arayüz ölçeği, Google Play API 36, uyumluluk denetimi, Godot skill'leri.

## v3.0.2
- Google Play uyumluluk ve performans düzeltmeleri.
