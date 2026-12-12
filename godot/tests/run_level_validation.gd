## Bağımsız seviye doğrulaması: kayıtlı çözümü oynatmak yerine, her klasik seviyede
## hedefin gerçek hamle kurallarıyla (PuzzleLogic.step) ulaşılabilir olduğunu ve
## en kısa çözümün par değerine eşit olduğunu BFS ile kanıtlar.
## Çalıştır: godot --headless --path godot --script res://tests/run_level_validation.gd
## Kanonik veri: res://data/levels.json (kaynak: tools/levels.src.mjs, üretici: tools/build.mjs)
extends SceneTree

const MAX_STATES := 400000

## Ziyaret anahtarı: konum + dinamik durum (PuzzleLogic.state_key) + bakış yönü + top yönleri.
## Yön anahtara dahil edilmezse aynı hücreye farklı yönden varışlar yanlışlıkla elenir.
func _key(L: PuzzleLogic, s: Dictionary) -> String:
	var bl := []
	for b in s["balls"]:
		bl.append("x" if b == null else str(b["p"]) + ":" + str(b["d"]))
	return "%s|f=%d|b=%s" % [PuzzleLogic.state_key(s), int(s["f"]), str(bl)]

## JS çözücüyle (web/js/engine.js actionsFor) aynı eylem kümesi.
func _actions(L: PuzzleLogic) -> Array:
	var acts := []
	for d in 4:
		acts.append({"t": "move", "d": d})
	for i in L.rotators.size():
		acts.append({"t": "rot", "i": i, "s": 1})
		acts.append({"t": "rot", "i": i, "s": -1})
	for i in L.sliders.size():
		if L.is_manual(i):
			acts.append({"t": "slide", "i": i, "s": 1})
			acts.append({"t": "slide", "i": i, "s": -1})
	if not L.links.is_empty():
		acts.append({"t": "view", "s": 1})
		acts.append({"t": "view", "s": -1})
	return acts

## 0-1 BFS: "view" eylemi hamle sayacını artırmaz, diğerleri 1 artırır.
## Dönüş: en kısa hamle sayısı; ulaşılamazsa -1; durum sınırı aşılırsa -2.
func _min_moves(L: PuzzleLogic) -> int:
	var s0 := L.initial_state()
	if L.is_win(s0):
		return 0
	var acts := _actions(L)
	var dist := {_key(L, s0): 0}
	var q: Array = [{"s": s0, "d": 0}]
	var head := 0
	while head < q.size():
		var node: Dictionary = q[head]
		head += 1
		var s: Dictionary = node["s"]
		var d0 := int(node["d"])
		if d0 != int(dist.get(_key(L, s), -999)):
			continue
		if L.is_win(s):
			return d0
		for a in acts:
			var r := L.step(s, a)
			if not r["ok"]:
				continue
			var s2: Dictionary = r["state"]
			if s2["dead"]:
				continue
			var nd := int(s2["moves"])
			var k := _key(L, s2)
			if dist.has(k) and int(dist[k]) <= nd:
				continue
			dist[k] = nd
			if dist.size() > MAX_STATES:
				return -2
			if String(a["t"]) == "view":
				q.insert(head, {"s": s2, "d": nd})
			else:
				q.append({"s": s2, "d": nd})
	return -1

## Tek seviye kuralı: hedefe ulaşılabilir VE en kısa çözüm par'a eşit.
## Dönüş: "" = geçerli, değilse hata açıklaması.
func _validate(def: Dictionary) -> String:
	var L := PuzzleLogic.new()
	L.load_level(def.duplicate(true))
	var m := _min_moves(L)
	if m == -2:
		return "durum sınırı aşıldı (MAX_STATES=%d)" % MAX_STATES
	if m < 0:
		return "hedefe ulaşılamıyor"
	if int(def.get("par", 0)) > 0 and m != int(def["par"]):
		return "en kısa çözüm %d hamle, par %d" % [m, int(def["par"])]
	return ""

func _init() -> void:
	var fails := []
	# --- Öz testler: doğrulayıcının kabul/ret davranışını bellek içi örneklerle kilitle ---
	var ok_def := {"name": "öz-test geçerli", "boxes": [[0, 0, 0, 2, 0, 0]],
		"start": [0, 1, 0], "goal": [2, 1, 0], "par": 2}
	if _validate(ok_def) != "":
		fails.append("öz-test: geçerli seviye reddedildi (%s)" % _validate(ok_def))
	var unreachable := {"name": "öz-test ulaşılamaz", "boxes": [[0, 0, 0, 0, 0, 0], [2, 0, 0, 2, 0, 0]],
		"start": [0, 1, 0], "goal": [2, 1, 0], "par": 1}
	if _validate(unreachable) == "":
		fails.append("öz-test: ulaşılamaz seviye kabul edildi")
	var bad_par := ok_def.duplicate(true)
	bad_par["name"] = "öz-test par uyumsuz"
	bad_par["par"] = 5
	if _validate(bad_par) == "":
		fails.append("öz-test: par ile uyumsuz seviye kabul edildi")
	# --- Kanonik seviyeler: tools/levels.src.mjs -> tools/build.mjs -> res://data/levels.json ---
	var f := FileAccess.open("res://data/levels.json", FileAccess.READ)
	if f == null:
		print("level_validation: res://data/levels.json açılamadı")
		quit(1)
		return
	var levels: Array = JSON.parse_string(f.get_as_text())
	if levels.is_empty():
		fails.append("kanonik seviye listesi boş")
	for i in levels.size():
		var err := _validate(levels[i])
		if err != "":
			fails.append("#%d %s: %s" % [i + 1, String(levels[i].get("name", "?")), err])
		print("Seviye %d (%s): %s" % [i + 1, String(levels[i].get("name", "?")), "ULAŞILABİLİR+PAR UYUMLU" if err == "" else "HATA — " + err])
	print("level_validation: %d/%d kanonik seviye doğrulandı · %s" % [levels.size() - fails.size(), levels.size(), "TAMAM" if fails.is_empty() else "HATA " + str(fails)])
	quit(0 if fails.is_empty() else 1)
