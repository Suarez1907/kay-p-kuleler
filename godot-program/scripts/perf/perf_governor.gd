## Akıcılık yöneticisi:
##  1) Varlık önbelleği + gerçek Vulkan pipeline / shader ön-ısıtma: devre elemanı, bulmaca, robot,
##     tema, 2K PBR materyaller, özel .gdshader'lar, MultiMesh, ReflectionProbe ve GPUParticles3D aynı
##     MSAA örnekleme sayısıyla gizli SubViewport'ta önceden derlenir. Oyun sırasında boru hattı takılması olmaz.
##  2) GPU profili (Dimensity / Mali-G1 Ultra / Adreno TBDR uyumu): mobil TBDR bellek taşmasını önleyen
##     gölge atlası (2048) ve MSAA (2x) dengesiyle konsol kalitesi korunur.
##  3) Otomatik kalite, dinamik FSR 1.0 çözünürlük ölçekleme, boşta 30 FPS ve termal koruma.
class_name PerfGovernor
extends Node

signal quality_picked(level: int)

const WARM_DIRS := ["res://assets/models/components/", "res://assets/models/puzzle/", "res://assets/models/themes/",
	"res://assets/models/backdrops/"]
const WARM_FILES := ["res://assets/models/robot.glb", "res://assets/models/scenes/title_diorama.glb"]

var cache: Array = []                # yüklenen kaynaklar burada tutulur (önbellekten düşmesin)
var warm_done := false
var vp: Viewport
var base_scale := 1.0                # grafik ayarının ölçeği
var dyn_scale := 1.0
var target_ms := 16.67
var enabled := true
var _ft: Array = []
var _over := 0.0
var _under := 0.0
var _bench := {}
var _queue: Array = []
var _warm_vp: SubViewport
var _warm_frames := 0
var _settle_frames := 0

var hz := 60.0
var fps_cap := 60                    # Ayarlar: 60 (varsayılan) ya da 120
var busy := false                    # main her kare bildirir: Robo çalışıyor, kamera/animasyon hareketli…
var smart_protection := true
var gpu_vendor := ""
var gpu_name := ""
var gpu_family := "unknown"
var flagship_gpu := false
var _idle_t := 0.0
var _hot_t := 0.0
var _thermal_t := 0.0                # > 0 iken ısınma koruması: sınır 45
const IDLE_AFTER := 2.0
const IDLE_FPS := 30
const THERMAL_FPS := 45
const WARM_BUDGET_USEC := 8000

func setup(viewport: Viewport) -> void:
	vp = viewport
	detect_gpu()
	hz = DisplayServer.screen_get_refresh_rate()
	if is_nan(hz) or is_inf(hz) or hz <= 1.0:   # bazı sürücüler -1 ya da NaN döndürür
		hz = 60.0
	hz = clampf(hz, 30.0, 144.0)
	target_ms = 1000.0 / hz
	set_fps_cap(fps_cap)

func detect_gpu() -> void:
	var v = RenderingServer.get_video_adapter_vendor()
	var n = RenderingServer.get_video_adapter_name()
	gpu_vendor = str(v) if v != null else ""
	gpu_name = str(n) if n != null else ""
	var low := (gpu_vendor + " " + gpu_name).to_lower()
	if low.contains("mali") or low.contains("immortalis") or low.contains("dimensity") or low.contains("arm"):
		gpu_family = "mali"
	elif low.contains("adreno") or low.contains("qualcomm"):
		gpu_family = "adreno"
	elif low.contains("apple"):
		gpu_family = "apple"
	else:
		gpu_family = "unknown"
	flagship_gpu = low.contains("mali-g1") or low.contains("immortalis-g9") or low.contains("immortalis-g7") \
		or low.contains("mali-g720") or low.contains("adreno 8") or low.contains("adreno 7") \
		or low.contains("apple") or low.contains("nvidia") or low.contains("geforce") or low.contains("radeon")

func recommended_msaa(gfx: int) -> int:
	if gfx <= 0:
		return Viewport.MSAA_DISABLED
	if OS.has_feature("mobile") or gpu_family in ["mali", "adreno"]:
		return Viewport.MSAA_2X      # TBDR karo belleğine tam sığar; 4x'e göre yarı bant genişliği
	return Viewport.MSAA_2X if gfx == 1 else Viewport.MSAA_4X

func recommended_shadow_atlas(gfx: int) -> int:
	return 1024 if gfx <= 0 else 2048

func sync_warmup_msaa() -> void:
	if _warm_vp != null and is_instance_valid(_warm_vp) and vp != null:
		_warm_vp.msaa_3d = vp.msaa_3d

func notify_scene_switch() -> void:
	_ft.clear()
	_over = 0.0
	_under = 0.0
	_hot_t = 0.0
	_settle_frames = 8

func set_smart_protection(on: bool) -> void:
	smart_protection = on
	if not on:
		_idle_t = 0.0
		_thermal_t = 0.0
	_apply_fps()

func set_fps_cap(cap: int) -> void:
	fps_cap = cap
	res_target_ms = 1000.0 / float(mini(fps_cap, int(round(hz))))
	_apply_fps()

## Kullanıcı dokundu / bir şey değişti: hemen tam kare hızına dön
func touch() -> void:
	_idle_t = 0.0
	if Engine.max_fps != current_cap():
		_apply_fps()

func current_cap() -> int:
	var c := mini(fps_cap, int(round(hz)))
	if smart_protection:
		if _thermal_t > 0.0:
			c = mini(c, THERMAL_FPS)
		if _idle_t > IDLE_AFTER and not busy:
			c = mini(c, IDLE_FPS)
	return c

func _apply_fps() -> void:
	var c := current_cap()
	if Engine.max_fps != c:
		Engine.max_fps = c
		_ft.clear()

func set_base_scale(s: float) -> void:
	base_scale = s
	dyn_scale = s
	_ft.clear()
	_apply()

var res_target_ms := 1000.0 / 60.0

func _apply() -> void:
	if vp != null:
		vp.scaling_3d_scale = clampf(dyn_scale, 0.5, 2.0)
		# ölçek 1'in altına inmek zorunda kalırsa FSR 1.0 (kenar duyarlı keskinleştirmeli büyütme): aynı maliyette
		# bilinear'dan çok daha net; tam çözünürlükte ölçekleme yapılmaz
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if vp.scaling_3d_scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.fsr_sharpness = 0.2

# ---------------------------------------------------------------------------
# varlık önbelleği + gerçek Vulkan shader/pipeline ısıtma
## extra: önceden yüklenecek ek kaynaklar (ör. uyumlu fırınlanmış sahne)
func start_warmup(extra: Array = []) -> void:
	if _warm_vp != null and is_instance_valid(_warm_vp):
		_warm_vp.queue_free()
		_warm_vp = null
	warm_done = false
	_warm_frames = 0
	_queue = []
	for f in extra:
		if ResourceLoader.exists(f):
			_queue.append(f)
	for f in WARM_FILES:
		if ResourceLoader.exists(f) and not (f in _queue):
			_queue.append(f)
	for d in WARM_DIRS:
		var da := DirAccess.open(d)
		if da == null:
			continue
		for fn in da.get_files():
			var f := fn.trim_suffix(".remap").trim_suffix(".import")
			if f.ends_with(".glb") and not (d + f) in _queue and ResourceLoader.exists(d + f):
				_queue.append(d + f)
	# dokular (PBR setleri, PCB, arayüz ikonları) de önceden yüklenir
	for d in ["res://assets/textures/pbr/", "res://assets/ui/"]:
		_add_textures(d)
	_warm_vp = SubViewport.new()
	_warm_vp.size = Vector2i(96, 96)
	_warm_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_warm_vp.own_world_3d = true
	if vp != null:
		_warm_vp.msaa_3d = vp.msaa_3d
	add_child(_warm_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 4.0)
	_warm_vp.add_child(cam)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_bake_mode = Light3D.BAKE_DYNAMIC
	_warm_vp.add_child(sun)
	sun.rotation = Vector3(-0.9, 0.6, 0)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.25
	_warm_vp.add_child(fill)
	fill.rotation = Vector3(0.4, -2.2, 0)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	# oyunun gerçek ortamı (HDRI ortam/yansıma ışığı, AgX, parlama): aynı shader/pipeline varyantları ısınır
	StudioLighting.apply(env, StudioLighting.STUDIO, 1.0, 0.65, 1.0)
	we.environment = env
	_warm_vp.add_child(we)
	_spawn_shader_probes()

func _spawn_shader_probes() -> void:
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.2, 0.2, 0.2)
	var tiny_xf := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0))
	# 1) 2K PBR malzeme bankası (hem statik hem dinamik GI varyantları)
	for set_name in PBRMaterialBank.SETS:
		var mat := PBRMaterialBank.material(set_name)
		if mat == null:
			continue
		for gi in [GeometryInstance3D.GI_MODE_STATIC, GeometryInstance3D.GI_MODE_DYNAMIC]:
			var mi := MeshInstance3D.new()
			mi.mesh = box_mesh
			mi.material_override = mat
			mi.gi_mode = gi
			mi.transform = tiny_xf
			mi.set_meta("warm_static", true)
			_warm_vp.add_child(mi)
	# 2) Oyun içi özel shader'lar (chapter_block, component, pcb, robot_face, glow_overlay, alpha/shadow)
	for spath in ["res://shaders/chapter_block.gdshader", "res://shaders/component.gdshader",
			"res://shaders/pcb.gdshader", "res://shaders/robot_face.gdshader", "res://shaders/glow_overlay.gdshader"]:
		if not ResourceLoader.exists(spath):
			continue
		var sh := load(spath)
		if sh is Shader:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			if spath.ends_with("pcb.gdshader") and ResourceLoader.exists(AssetLoader.PBR + "pcb_detail/albedo.png"):
				sm.set_shader_parameter("detail_albedo", load(AssetLoader.PBR + "pcb_detail/albedo.png"))
				sm.set_shader_parameter("detail_normal", load(AssetLoader.PBR + "pcb_detail/normal.png"))
				sm.set_shader_parameter("detail_mask", load(AssetLoader.PBR + "pcb_detail/mask.png"))
				sm.set_shader_parameter("detail_mix", 1.0)
			var mi := MeshInstance3D.new()
			mi.mesh = box_mesh
			mi.material_override = sm
			mi.set_meta("warm_static", true)
			_warm_vp.add_child(mi)
	# 3) Walk-cap MultiMesh shader'ı
	if ResourceLoader.exists("res://shaders/walk_cap.gdshader"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = PlaneMesh.new()
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var wsm := ShaderMaterial.new()
		wsm.shader = load("res://shaders/walk_cap.gdshader")
		mmi.material_override = wsm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("warm_static", true)
		_warm_vp.add_child(mmi)
	# 4) Yarı saydam / emisyon / gölge vekili boru hatları
	var alpha_m := StandardMaterial3D.new()
	alpha_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	alpha_m.emission_enabled = true
	alpha_m.emission = Color.CYAN
	var ami := MeshInstance3D.new()
	ami.mesh = box_mesh
	ami.material_override = alpha_m
	ami.set_meta("warm_static", true)
	_warm_vp.add_child(ami)
	var shadow_mi := MeshInstance3D.new()
	shadow_mi.mesh = box_mesh
	shadow_mi.material_override = StandardMaterial3D.new()
	shadow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow_mi.set_meta("warm_static", true)
	_warm_vp.add_child(shadow_mi)
	# 5) GPUParticles3D (turbulence compute + additive billboard draw)
	var gp := GPUParticles3D.new()
	gp.amount = 4
	gp.lifetime = 0.2
	gp.emitting = true
	var pm := ParticleProcessMaterial.new()
	pm.turbulence_enabled = true
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = qm
	gp.draw_pass_1 = q
	gp.set_meta("warm_static", true)
	_warm_vp.add_child(gp)
	# 6) OmniLight3D + ReflectionProbe (probe & point light shader varyantları)
	var ol := OmniLight3D.new()
	ol.omni_range = 2.0
	_warm_vp.add_child(ol)
	var rp := ReflectionProbe.new()
	rp.size = Vector3(4, 4, 4)
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.enable_shadows = false
	_warm_vp.add_child(rp)

func _add_textures(d: String) -> void:
	var da := DirAccess.open(d)
	if da == null:
		return
	for sub in da.get_directories():
		_add_textures(d + sub + "/")
	for fn in da.get_files():
		var f := fn.trim_suffix(".import").trim_suffix(".remap")
		if (f.ends_with(".png") or f.ends_with(".jpg")) and not (d + f) in _queue and ResourceLoader.exists(d + f):
			_queue.append(d + f)

func _process(dt: float) -> void:
	if not warm_done and _warm_vp != null:
		_warm_step()
	_idle_t = 0.0 if busy else _idle_t + dt
	if _thermal_t > 0.0:
		_thermal_t = maxf(0.0, _thermal_t - dt)
	_apply_fps()
	_track(dt)

func _warm_step() -> void:
	# zaman bütçeli yükleme: kare başına en fazla WARM_BUDGET_USEC harcanır (en az 1 dosya), UI donmaz
	for c in _warm_vp.get_children():
		if c.has_meta("warm"):
			c.queue_free()
	if _queue.is_empty():
		_warm_frames += 1
		if _warm_frames > 3:
			warm_done = true
			_warm_vp.queue_free()
			_warm_vp = null
		return
	var t0 := Time.get_ticks_usec()
	var done_in_frame := 0
	while not _queue.is_empty():
		var f: String = _queue.pop_front()
		var res = load(f)
		done_in_frame += 1
		if res != null:
			cache.append(res)
			if res is PackedScene:
				var inst: Node = (res as PackedScene).instantiate()
				if inst is Node3D:
					AssetLoader.enhance_materials(inst)
					inst.set_meta("warm", true)
					(inst as Node3D).scale = Vector3.ONE * 0.2
					_warm_vp.add_child(inst)
				else:
					inst.free()
		if done_in_frame >= 4 or Time.get_ticks_usec() - t0 >= WARM_BUDGET_USEC:
			break

func progress() -> float:
	return 1.0 if warm_done else 1.0 - float(_queue.size()) / maxf(1.0, float(_queue.size() + cache.size()))

# ---------------------------------------------------------------------------
# kare süresi izleme: dinamik çözünürlük + ilk açılış ölçümü
func _track(dt: float) -> void:
	if _settle_frames > 0:
		_settle_frames -= 1
		return
	var ms := dt * 1000.0
	_ft.append(ms)
	if _ft.size() > 60:
		_ft.pop_front()
	if not _bench.is_empty():
		if int(_bench["skip"]) > 0:
			_bench["skip"] = int(_bench["skip"]) - 1
		else:
			(_bench["samples"] as Array).append(ms)
			if (_bench["samples"] as Array).size() >= 120:
				var s: Array = _bench["samples"]
				s.sort()
				# en kötü %10 aykırı kareyi dışla (arka plan OS takılması amiral gemisi GPU'yu düşürmesin)
				var keep := maxi(1, int(s.size() * 0.9))
				var sum := 0.0
				for k in keep:
					sum += float(s[k])
				var avg := sum / float(keep)
				var lvl := 2
				if avg > res_target_ms * 2.1:
					lvl = 0
				elif avg > res_target_ms * 1.4:
					lvl = 1
				_bench = {}
				quality_picked.emit(lvl)
	if not enabled or not warm_done or _ft.size() < 30:
		return
	var avg2 := 0.0
	for v in _ft:
		avg2 += v
	avg2 /= _ft.size()
	var goal_ms := 1000.0 / float(maxi(1, Engine.max_fps if Engine.max_fps > 0 else 60))
	# ısınma: tam hızda kareler 8 sn boyunca hedefin belirgin altında → 90 sn boyunca 45 FPS sınırı
	if smart_protection and Engine.max_fps >= 55 and avg2 > goal_ms * 1.35:
		_hot_t += dt
		if _hot_t > 8.0 and _thermal_t <= 0.0:
			_thermal_t = 90.0
			_hot_t = 0.0
	else:
		_hot_t = maxf(0.0, _hot_t - dt)
	if avg2 > goal_ms * 1.2:
		_over += dt
		_under = 0.0
	elif avg2 < goal_ms * 0.85:
		_under += dt
		_over = 0.0
	else:
		_over = 0.0
		_under = 0.0
	if _over > 1.5 and dyn_scale > 0.6:
		dyn_scale = maxf(0.6, dyn_scale - 0.1)
		_over = 0.0
		_ft.clear()
		_apply()
	elif _under > 4.0 and dyn_scale < base_scale:
		dyn_scale = minf(base_scale, dyn_scale + 0.05)
		_under = 0.0
		_apply()

## İlk açılış ölçümü: ısıtma bittikten sonra 10 oturma karesi + 120 örnek
func start_benchmark() -> void:
	_bench = {"skip": 10, "samples": []}

func fps() -> float:
	if _ft.is_empty():
		return 0.0
	var s := 0.0
	for v in _ft:
		s += v
	return 1000.0 / maxf(0.1, s / _ft.size())

func frame_ms() -> float:
	return 1000.0 / maxf(0.1, fps())

func stats() -> Dictionary:
	var sc := vp.scaling_3d_scale if vp != null else 1.0
	return {
		"fps": roundi(fps()),
		"frame_ms": snappedf(frame_ms(), 0.1),
		"gpu": gpu_name,
		"family": gpu_family,
		"flagship": flagship_gpu,
		"scale": snappedf(sc, 0.01),
		"cap": current_cap(),
		"idle": _idle_t > IDLE_AFTER and not busy,
		"thermal": _thermal_t > 0.0,
	}
