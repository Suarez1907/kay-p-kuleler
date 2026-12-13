class_name QRCode
extends RefCounted
## Bağımlılıksız QR kod üreticisi (ISO/IEC 18004, bayt kipi, hata düzeltme M, sürüm 1–40).
## Kule kodları (KKL1:…) ekranda QR olarak gösterilir; başka bir telefonun kamerası okuyup metni kopyalar.
## Algoritma Nayuki'nin açık QR kod üreticisini izler.

const ECC_PER_BLOCK := [-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28,
	28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28]
const NUM_BLOCKS := [-1, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23,
	25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49]
const ECL_FORMAT_BITS := 0   # M

var size := 0
var version := 0
var _mod: Array = []    # [y][x] bool
var _fn: Array = []     # işlev desenleri (veri yazılmaz)

## Metni QR matrisine çevirir: satır satır bool dizileri (true = koyu). Sığmazsa boş dizi.
static func encode(text: String) -> Array:
	var q := QRCode.new()
	if not q._build(text.to_utf8_buffer()):
		return []
	return q._mod

## Matristen kenar boşluklu (4 modül) siyah-beyaz görüntü
static func to_image(m: Array, scale := 8) -> Image:
	var n := m.size()
	var border := 4
	var px := (n + border * 2) * scale
	var img := Image.create(px, px, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if m[y][x]:
				img.fill_rect(Rect2i((x + border) * scale, (y + border) * scale, scale, scale), Color.BLACK)
	return img

static func _raw_modules(ver: int) -> int:
	var r := (16 * ver + 128) * ver + 64
	if ver >= 2:
		var na := ver / 7 + 2
		r -= (25 * na - 10) * na - 55
		if ver >= 7:
			r -= 36
	return r

static func _data_codewords(ver: int) -> int:
	return _raw_modules(ver) / 8 - ECC_PER_BLOCK[ver] * NUM_BLOCKS[ver]

func _build(data: PackedByteArray) -> bool:
	var ver := 0
	for v in range(1, 41):
		var bits := 4 + (8 if v <= 9 else 16) + data.size() * 8
		if bits <= _data_codewords(v) * 8:
			ver = v
			break
	if ver == 0:
		return false
	version = ver
	size = ver * 4 + 17
	# bit tamponu
	var bb: Array = []
	_append(bb, 4, 4)
	_append(bb, data.size(), 8 if ver <= 9 else 16)
	for b in data:
		_append(bb, b, 8)
	var cap := _data_codewords(ver) * 8
	_append(bb, 0, mini(4, cap - bb.size()))
	_append(bb, 0, (8 - bb.size() % 8) % 8)
	var pad := 0xEC
	while bb.size() < cap:
		_append(bb, pad, 8)
		pad = 0x11 if pad == 0xEC else 0xEC
	var cw := PackedByteArray()
	cw.resize(bb.size() / 8)
	for i in bb.size():
		cw[i >> 3] |= int(bb[i]) << (7 - (i & 7))
	var all := _add_ecc(cw)
	for y in size:
		var row := []
		var frow := []
		row.resize(size)
		frow.resize(size)
		row.fill(false)
		frow.fill(false)
		_mod.append(row)
		_fn.append(frow)
	_draw_functions()
	_draw_codewords(all)
	# en düşük cezalı maske
	var best := 0
	var best_pen := 1 << 30
	for m in 8:
		_apply_mask(m)
		_draw_format(m)
		var p := _penalty()
		if p < best_pen:
			best_pen = p
			best = m
		_apply_mask(m)
	_apply_mask(best)
	_draw_format(best)
	return true

static func _append(bb: Array, val: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		bb.append((val >> i) & 1)

func _add_ecc(data: PackedByteArray) -> PackedByteArray:
	var nb: int = NUM_BLOCKS[version]
	var ecl: int = ECC_PER_BLOCK[version]
	var raw := _raw_modules(version) / 8
	var n_short := nb - raw % nb
	var short_len := raw / nb
	var div := _rs_divisor(ecl)
	var blocks := []
	var k := 0
	for i in nb:
		var dlen := short_len - ecl + (0 if i < n_short else 1)
		var dat := data.slice(k, k + dlen)
		k += dlen
		var ecc := _rs_remainder(dat, div)
		if i < n_short:
			dat.append(0)
		dat.append_array(ecc)
		blocks.append(dat)
	var out := PackedByteArray()
	for i in (blocks[0] as PackedByteArray).size():
		for j in blocks.size():
			if i != short_len - ecl or j >= n_short:
				out.append(blocks[j][i])
	return out

static func _gf_mul(x: int, y: int) -> int:
	var z := 0
	for i in range(7, -1, -1):
		z = (z << 1) ^ ((z >> 7) * 0x11D)
		z ^= ((y >> i) & 1) * x
	return z & 0xFF

static func _rs_divisor(degree: int) -> PackedByteArray:
	var r := PackedByteArray()
	r.resize(degree)
	r[degree - 1] = 1
	var root := 1
	for i in degree:
		for j in degree:
			r[j] = _gf_mul(r[j], root)
			if j + 1 < degree:
				r[j] ^= r[j + 1]
		root = _gf_mul(root, 0x02)
	return r

static func _rs_remainder(data: PackedByteArray, div: PackedByteArray) -> PackedByteArray:
	var r := PackedByteArray()
	r.resize(div.size())
	for b in data:
		var factor := b ^ r[0]
		r.remove_at(0)
		r.append(0)
		for i in div.size():
			r[i] ^= _gf_mul(div[i], factor)
	return r

func _set_fn(x: int, y: int, dark: bool) -> void:
	_mod[y][x] = dark
	_fn[y][x] = true

func _draw_functions() -> void:
	for i in size:
		_set_fn(6, i, i % 2 == 0)
		_set_fn(i, 6, i % 2 == 0)
	for c in [Vector2i(3, 3), Vector2i(size - 4, 3), Vector2i(3, size - 4)]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var xx: int = c.x + dx
				var yy: int = c.y + dy
				if xx >= 0 and xx < size and yy >= 0 and yy < size:
					var dist := maxi(absi(dx), absi(dy))
					_set_fn(xx, yy, dist != 2 and dist != 4)
	var pos := _align_positions()
	var n := pos.size()
	for i in n:
		for j in n:
			if (i == 0 and j == 0) or (i == 0 and j == n - 1) or (i == n - 1 and j == 0):
				continue
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_set_fn(pos[i] + dx, pos[j] + dy, maxi(absi(dx), absi(dy)) != 1)
	_draw_format(0)
	if version >= 7:
		var rem := version
		for _i in 12:
			rem = (rem << 1) ^ ((rem >> 11) * 0x1F25)
		var bits := (version << 12) | rem
		for i in 18:
			var bit := ((bits >> i) & 1) != 0
			var a := size - 11 + i % 3
			var b := i / 3
			_set_fn(a, b, bit)
			_set_fn(b, a, bit)

func _align_positions() -> Array:
	if version == 1:
		return []
	var na := version / 7 + 2
	var step := (version * 8 + na * 3 + 5) / (na * 4 - 4) * 2
	var r := []
	for i in na - 1:
		r.append(size - 7 - i * step)
	r.append(6)
	r.reverse()
	return r

func _draw_format(mask: int) -> void:
	var data := (ECL_FORMAT_BITS << 3) | mask
	var rem := data
	for _i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	var bits := ((data << 10) | rem) ^ 0x5412
	var bit := func(i: int) -> bool: return ((bits >> i) & 1) != 0
	for i in range(0, 6):
		_set_fn(8, i, bit.call(i))
	_set_fn(8, 7, bit.call(6))
	_set_fn(8, 8, bit.call(7))
	_set_fn(7, 8, bit.call(8))
	for i in range(9, 15):
		_set_fn(14 - i, 8, bit.call(i))
	for i in range(0, 8):
		_set_fn(size - 1 - i, 8, bit.call(i))
	for i in range(8, 15):
		_set_fn(8, size - 15 + i, bit.call(i))
	_set_fn(8, size - 8, true)

func _draw_codewords(data: PackedByteArray) -> void:
	var i := 0
	var total := data.size() * 8
	var right := size - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in size:
			for j in 2:
				var x := right - j
				var upward := ((right + 1) & 2) == 0
				var y := size - 1 - vert if upward else vert
				if not _fn[y][x] and i < total:
					_mod[y][x] = ((data[i >> 3] >> (7 - (i & 7))) & 1) != 0
					i += 1
		right -= 2

func _apply_mask(m: int) -> void:
	for y in size:
		for x in size:
			if _fn[y][x]:
				continue
			var inv := false
			match m:
				0: inv = (x + y) % 2 == 0
				1: inv = y % 2 == 0
				2: inv = x % 3 == 0
				3: inv = (x + y) % 3 == 0
				4: inv = (x / 3 + y / 2) % 2 == 0
				5: inv = x * y % 2 + x * y % 3 == 0
				6: inv = (x * y % 2 + x * y % 3) % 2 == 0
				7: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
			if inv:
				_mod[y][x] = not _mod[y][x]

## Basitleştirilmiş ceza (kural 1: 5+ aynı renk dizisi, kural 2: 2×2 bloklar, kural 4: koyu/açık dengesi)
func _penalty() -> int:
	var p := 0
	var dark := 0
	for y in size:
		var run_r := 1
		var run_c := 1
		for x in size:
			if _mod[y][x]:
				dark += 1
			if x > 0:
				if _mod[y][x] == _mod[y][x - 1]:
					run_r += 1
					if run_r == 5:
						p += 3
					elif run_r > 5:
						p += 1
				else:
					run_r = 1
				if _mod[x][y] == _mod[x - 1][y]:
					run_c += 1
					if run_c == 5:
						p += 3
					elif run_c > 5:
						p += 1
				else:
					run_c = 1
			if x > 0 and y > 0:
				var c: bool = _mod[y][x]
				if c == _mod[y][x - 1] and c == _mod[y - 1][x] and c == _mod[y - 1][x - 1]:
					p += 3
	var total := size * size
	var k := (absi(dark * 20 - total * 10) + total - 1) / total - 1
	p += maxi(0, k) * 10
	return p
