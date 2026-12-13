class_name I18n
extends RefCounted
## Dil desteği. Kaynak dil Türkçe: metinler kodda Türkçe yazılır, locale/<dil>.json Türkçe → hedef dil eşlemesidir.
## Control düğümleri (Label, Button, RichTextLabel…) metinlerini Godot'un otomatik çevirisiyle gösterir; biçimlenen
## ya da birleştirilen metinler kodda I18n.t("…") ile sarılır. İlk çağrıda dil, kayıttaki "lang" alanından ya da
## telefonun dilinden seçilir (Türkçe değilse İngilizce).

const LANGS := ["tr", "en"]
const NAMES := {"tr": "Türkçe", "en": "English"}
const SAVE_PATH := "user://ilerleme.json"

static var _ready := false
static var lang := "tr"

## Türkçe metnin etkin dildeki karşılığı (karşılığı yoksa metnin kendisi)
static func t(s: String) -> String:
	if not _ready:
		setup()
	if lang == "tr":
		return s
	return String(TranslationServer.translate(s))

static func setup(force := "") -> void:
	_ready = true
	var want := force
	if OS.get_environment("KK_LANG") != "":   # testler/ekran görüntüleri için
		want = OS.get_environment("KK_LANG")
	if want == "":
		want = _saved_lang()
	if want == "":
		want = "tr" if OS.get_locale_language() == "tr" else "en"
	if not (want in LANGS):
		want = "en"
	for code in LANGS:
		if code == "tr":
			continue
		if TranslationServer.get_translation_object(code) == null:
			var path := "res://locale/%s.json" % code
			if FileAccess.file_exists(path):
				var d = JSON.parse_string(FileAccess.get_file_as_string(path))
				if d is Dictionary:
					var trn := Translation.new()
					trn.locale = code
					for k in d:
						trn.add_message(k, d[k])
					TranslationServer.add_translation(trn)
	lang = want
	TranslationServer.set_locale(want)

static func _saved_lang() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if d is Dictionary and d.get("lang", "") is String:
		return String(d.get("lang", ""))
	return ""
