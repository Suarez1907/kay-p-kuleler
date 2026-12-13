class_name SaveIO
extends RefCounted
## İlerleme kaydının dosya işleri: güvenli yazma (geçici dosya + .bak), bozuk kayıtta yedekten okuma,
## KK1 yedek kodunun türü denetlenerek birleştirilmesi ve eski WebView sürümünden (LevelDB) taşıma.
## main.gd yalnızca ince sarmalayıcılarla bunları çağırır.


## Kaydı okur; dosya yoksa ya da JSON sözlük değilse null döner.
static func read(path: String):
	if not FileAccess.file_exists(path):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else null


## Ana kayıt bozuksa (yazarken uygulama kapanmış olabilir) bir önceki kayıt (.bak) kullanılır.
## Dönüş: [veri (Dictionary ya da null), yedekten mi geldi]
static func load_with_backup(path: String) -> Array:
	var d = read(path)
	if d != null:
		return [d, false]
	d = read(path + ".bak")
	return [d, d != null]


## Güvenli kayıt: önce geçici dosyaya yazılır ve okunup doğrulanır, sonra eski kayıt .bak olur ve yeni dosya
## yerine konur. Yazma sırasında uygulama kapanırsa ya ana kayıt ya da yedek sağlam kalır.
static func write_atomic(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	var main_name := path.get_file()
	if dir.file_exists(main_name):
		if dir.file_exists(main_name + ".bak"):
			dir.remove(main_name + ".bak")
		dir.rename(main_name, main_name + ".bak")
	if dir.rename(tmp.get_file(), main_name) != OK:
		# yeniden adlandırma olmadıysa (nadir) doğrudan yaz; .bak zaten önceki sağlam kayıt
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g == null:
			return false
		g.store_string(text)
	return true


static func is_num(v) -> bool:
	return v is int or v is float


static func export_code(progress: Dictionary) -> String:
	return "KK1:" + Marshalls.utf8_to_base64(JSON.stringify(progress))


## Web sürümüyle aynı KK1 kodu; mevcut ilerlemeyle birleştirir, hiçbir şey kaybolmaz.
## Elle bozulmuş kodlara karşı her alanın türü denetlenir; uymayan alan/girdi atlanır, içe aktarma yarıda kalmaz.
static func merge_code(progress: Dictionary, code: String, level_count: int) -> bool:
	code = code.strip_edges().replace("\n", "").replace(" ", "")
	if not code.begins_with("KK1:"):
		return false
	var data = JSON.parse_string(Marshalls.base64_to_utf8(code.substr(4)))
	if not (data is Dictionary) or not is_num(data.get("unlocked")):
		return false
	progress["unlocked"] = clampi(maxi(int(progress["unlocked"]), int(data["unlocked"])), 1, level_count)
	var best = data.get("best", {})
	if best is Dictionary:
		for k in best:
			var b = best[k]
			if not (k is String and String(k).is_valid_int() and b is Dictionary and is_num(b.get("blocks"))):
				continue
			var cur = progress["best"].get(k)
			if not (cur is Dictionary and is_num(cur.get("blocks"))) or int(b["blocks"]) < int(cur["blocks"]):
				var stars = b.get("stars", 1)
				progress["best"][k] = {"blocks": maxi(0, int(b["blocks"])), "stars": clampi(int(stars) if is_num(stars) else 1, 1, 3)}
	var progs = data.get("progs", {})
	if progs is Dictionary:
		for k in progs:
			if k is String and progs[k] is String and not progress["progs"].has(k):
				progress["progs"][k] = progs[k]
	var seen = data.get("seen", {})
	if seen is Dictionary:
		for k in seen:
			if k is String:
				progress["seen"][k] = 1
	return true


## LevelDB dosyalarında ilerleme JSON'unu arar (Latin-1 ya da UTF-16LE kodlu); en ileri olanı döndürür.
static func scan_leveldb(dir: String) -> String:
	var d := DirAccess.open(dir)
	if d == null:
		return ""
	var best := ""
	var best_score := -1
	for fn in d.get_files():
		if not (fn.ends_with(".log") or fn.ends_with(".ldb")):
			continue
		var bytes := FileAccess.get_file_as_bytes(dir.path_join(fn))
		for cand in _json_candidates(bytes):
			var data = JSON.parse_string(cand)
			if data is Dictionary and data.has("unlocked") and data.has("best"):
				var score := int(data["unlocked"]) * 1000 + (data["best"] as Dictionary).size()
				if score > best_score:
					best_score = score
					best = cand
	return best


static func _json_candidates(bytes: PackedByteArray) -> Array:
	var out := []
	var pats := [["{\"unlocked\":".to_ascii_buffer(), 1], ["{\"unlocked\":".to_utf16_buffer(), 2]]
	for pat in pats:
		var needle: PackedByteArray = pat[0]
		var step: int = pat[1]
		var i := 0
		while true:
			i = _find_bytes(bytes, needle, i)
			if i < 0:
				break
			var depth := 0
			var j := i
			var chars := PackedByteArray()
			while j < bytes.size():
				var c := bytes[j]
				chars.append(c)
				if c == 0x7B:
					depth += 1
				elif c == 0x7D:
					depth -= 1
					if depth == 0:
						break
				j += step
			if depth == 0:
				out.append(chars.get_string_from_utf8())
			i += needle.size()
	return out


static func _find_bytes(hay: PackedByteArray, needle: PackedByteArray, from: int) -> int:
	var n := needle.size()
	var first := needle[0]
	var i := hay.find(first, from)
	while i >= 0 and i + n <= hay.size():
		if hay.slice(i, i + n) == needle:
			return i
		i = hay.find(first, i + 1)
	return -1
