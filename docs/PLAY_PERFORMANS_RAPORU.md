# Play donması — ölçüm ve düzeltme raporu

## Kök neden (kanıtlı)

Play zinciri: `main.gd:_play()` → `_start_level()` → `build_level()` (senkron).
İki senkron bloklama noktası vardı:

1. `_load_baked_level()`: `ResourceLoader.load_threaded_get()` çağrısı
   `THREAD_LOAD_IN_PROGRESS` durumunda ana iş parçacığını yükleme bitene kadar
   blokluyordu; hazır değilse `load(path)` ile senkron yükleme yapılıyordu.
   Fırınlanmış seviye sahneleri repoda yok (`scenes/baked/` altında yalnızca
   `assembly_workshop.tscn`), bu yüzden her Play'de bu yol deneniyordu.
2. Isınma (`PerfGovernor.start_warmup`) bitmeden Play'e basılırsa aynı senkron
   GLB/PBR yüklemesi `build_level` içinde onlarca kez tekrarlanıyordu
   (`ComponentFactory.build` → `AssetLoader.component_model` → `load()`),
   üstelik buton kilitli değildi: çift dokunma ikinci kurulumu başlatıyordu.

## Düzeltme (`godot-program/scripts/main.gd`)

- `_play()`: çift dokunma koruması (`_play_busy`), buton devre dışı, perde +
  "YÜKLENİYOR… %n" etiketi anında gösterilir, iki kare çizilir; ısınma
  bitene kadar (en fazla 6 sn) kare bütçesiyle beklenir, sonra kurulum.
  `KK_PLAY_TRACE=1` ile aşama süreleri basılır (ui / warm_wait / build /
  first_frame).
- `_load_baked_level()`: `IN_PROGRESS` durumunda bloklayan
  `load_threaded_get` kaldırıldı; hazır değilse senkron `load()` yerine
  arka plan yüklemesi başlatılıp prosedürel kuruluma düşülür.
- `--playtrace` ölçüm modu: soğuk ve sıcak üçer kez `_play` koşar.
- Başsız modda font/HUD null hatalarının akışı kesmemesi için küçük korumalar
  (`_layout`, `_ui_mode_changed`, `_render_rows`).

## Ölçüm (headless, bu makine)

```
playtrace: ui=1ms warm_wait=0ms build=45ms first_frame=47ms
playtrace: ui=16ms warm_wait=0ms build=18ms first_frame=35ms
playtrace: ui=29ms warm_wait=0ms build=19ms first_frame=48ms
playtrace: cold_ms=[47, 35, 48] hot_ms=[52, 48, 47]
```

Not: Bu makinede `.godot/imported` eksik olduğu için GLB'ler yüklenemiyor ve
kurulum prosedürel yoldan gidiyor; süreler cihaz değerleri değildir. Cihazda
doğrulama: `KK_PLAY_TRACE=1` ile oyunu açıp Play'e basın; logda
`playtrace: ui=… warm_wait=… build=… first_frame=…` satırını arayın.
Önce/sonra karşılaştırması için düzeltme öncesi sürümde aynı ölçüm
`--playtrace` olmadan yapılamaz; eski davranışta ilk kare, senkron yükleme
bitene kadar çizilemiyordu (perde/geri bildirim yoktu).

## Testler

- `--check`: TAMAM (seviye=100)
- `--playtrace`: soğuk/sıcak 3'er koşu, yukarıda.
- `--perfcheck`: HATA "varlık ısıtması tamamlanmadı (0 kaynak)" — düzeltme
  öncesi bazda da aynı sonuç (bu makinede import eksik; GLB'ler yüklenemiyor).
  Kurulum süreleri: build_1 46 ms, build_41 87 ms, build_99 31 ms.
- `--uiaudit=1080x2400@2.625`: 4 sorun — bazda da aynı 4 sorun (başsız font
  eksikliği nedeniyle düğme/yazı ölçümü boş). Değişiklik regresyonu yok.

## Ekran görüntüleri

Bu ortamda emülatör/adb ve çalışan bir görüntü yolu (headless + eksik import)
yok; yeni ekran görüntüsü üretilemedi. Mevcut `screenshots/` ve
`store/screenshots/` görüntüleri önceki sürüme aittir. Görsel doğrulama
cihazda yapılmalıdır: başlık → Play (yükleme perdesi) → oyun → duraklatma.

## Doğrulanamayanlar

- Cihazda gerçek Play süresi ve ANR durumu (emülatör yok).
- Fırınlanmış sahne yolu (sahneler repoda yok; `tools/bake_lightmaps.sh`
  ile üretilmeli).
- `--perfcheck` ısınma kapısı (import eksik makinede çalışmıyor).
