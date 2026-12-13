# Kayıp Kuleler — repo notları

- Amaç: Godot 4.8 ile yapılan 3B programlama bulmacası; Android APK/AAB yayınları GitHub Releases üzerinden.
- Yapı: `godot-program/` (Godot projesi), `tools/` (export ve Play uyumluluk betikleri), imza anahtarı GitHub Secrets'ta (`docs/IMZA.md`), `.github/workflows/godot-program-android.yml` (APK yayın iş akışı).
- Sürüm kaynağı: `godot-program/project.godot` → `config/version`; workflow bu değeri okuyup `vX.Y.Z` etiketiyle release açar. `export_presets.cfg` içindeki `version/code` CI'da 2000+run no ile ezilir.
- Sürüm notları: kök `CHANGELOG.md`.
- Build/test: CI'da Godot headless testleri (seviye, tema, parça, varlık, sinematik, perf, layout, uiaudit) + APK/AAB dışa aktarımı; aynı iş akışı `ci_wait` ile izlenir.
- CI iş akışı: `.github/workflows/ci.yml` (zaman aşımı korumalı). Headless test komutları: `godot --headless --script res://tests/run_features.gd`, `godot --headless --script res://tests/run_clarity.gd`, `godot --headless --script res://tests/run_cinematics.gd`, `godot --headless --script res://tests/run_assets.gd`, `godot --headless --script res://tools/level_database_builder.gd -- --check` ve `godot --headless -- --autotest`.
- Tuzaklar: `*.import` dosyaları depoda tutulmalı (VRAM sıkıştırma ayarları CI'ya gitmezse bozulur); temiz içe aktarma ~1 saat sürer, önbellek şart; ışık haritaları ASTC, masaüstü biçimleri kapalı.
- İsim çakışması: `godot-program/tools/level_database_builder.gd::compress(cmds, use_p1, use_p2) -> {main,p1,p2}` komut sıkıştırır (gen-extra.mjs davranışı); kök `tools/level_database_builder.gd` içindeki aynı adlı fonksiyon PackedByteArray gzip sarmalayıcısıdır — karıştırma.
- CI: her headless Godot komutu OS `timeout` ile sınırlı (testler 180s, builder --check 600s); takılmayı erken kırmızıya çevirir. `tools/configure_pbr_imports.py` import'tan önce idempotent çalışır, .exr'lerde high_quality kapalıdır.
