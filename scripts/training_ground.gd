extends Node3D
class_name TrainingGround

# ==================== HABOB PRO — STAGE 2: TRUE FREE FIRE / PUBG TPP TRAINING GROUND ====================
# - Activates its own 3rd-Person Over-The-Shoulder Camera (_camera.make_current()!)
# - Remy is ALWAYS clearly visible on the left-center from head to boots, just like Free Fire & PUBG!
# - Press V or click "منظور" to switch between Classic Free Fire TPP and Wide PUBG TPP!
# - 4 Weapons: [1] AK-47 كلاش  [2] Shotgun M870  [3] Sniper Barrett .50  [4] Revolver .44

signal exit_to_lobby()

const CATEGORY_STATS: Dictionary = {
	"assault": {"dmg": 34, "rpm": 9.2, "mag": 30, "res": 150, "reload": 1.6, "range": 140.0, "pellets": 1, "spread": 0.014, "recoil": 0.022},
	"smg":     {"dmg": 24, "rpm": 12.0,"mag": 35, "res": 175, "reload": 1.4, "range": 100.0, "pellets": 1, "spread": 0.022, "recoil": 0.018},
	"pistol":  {"dmg": 48, "rpm": 2.8, "mag": 6,  "res": 60,  "reload": 1.5, "range": 95.0,  "pellets": 1, "spread": 0.008, "recoil": 0.042},
	"shotgun": {"dmg": 22, "rpm": 1.4, "mag": 8,  "res": 48,  "reload": 2.0, "range": 48.0,  "pellets": 6, "spread": 0.055, "recoil": 0.065},
	"sniper":  {"dmg": 95, "rpm": 0.9, "mag": 5,  "res": 30,  "reload": 2.3, "range": 240.0, "pellets": 1, "spread": 0.002, "recoil": 0.085}
}

var _font: Font
var _hud: CombatHUD
var _player_root: Node3D
var _character: CombatCharacter
var _camera: Camera3D
var _muzzle_flash_light: OmniLight3D

var _yaw: float = 0.0
var _pitch: float = -0.06
var _is_ads: bool = false
var _is_sprinting: bool = false
var _wide_tpp: bool = false
var _fire_held: bool = false
var _fire_cd: float = 0.0
var _reload_t: float = 0.0
var _recoil_pitch: float = 0.0
var _flash_t: float = 0.0

var _active_slot: int = 0
var _weapons_runtime: Array[Dictionary] = []
var _ammo_state: Array[Dictionary] = []

var _targets: Array[Dictionary] = []
var _tracers: Array[Dictionary] = []

var _sfx_shot: AudioStreamPlayer
var _sfx_reload: AudioStreamPlayer

func setup(font: Font) -> void:
	_font = font

func activate_camera() -> void:
	if _camera != null:
		_camera.make_current()

func _ready() -> void:
	_setup_sunlit_arena()
	_setup_player()
	_spawn_training_targets()
	_load_sfx()

	for sw in _character.slot_weapons:
		var cat: String = str(sw["category"])
		var base_s: Dictionary = (CATEGORY_STATS.get(cat, CATEGORY_STATS["assault"]) as Dictionary).duplicate()
		base_s["id"] = cat
		base_s["name"] = str(sw["name"])
		_weapons_runtime.append(base_s)
		_ammo_state.append({"mag": int(base_s["mag"]), "res": int(base_s["res"])})

	_hud = CombatHUD.new()
	add_child(_hud)
	_hud.setup(_font)
	for i in range(mini(_hud._slot_btns.size(), _weapons_runtime.size())):
		_hud._slot_btns[i].text = "[%d] %s" % [i + 1, str(_weapons_runtime[i]["name"])]

	_hud.weapon_slot_selected.connect(_select_slot)
	_hud.fire_state_changed.connect(func(h: bool): _fire_held = h)
	_hud.ads_toggled.connect(_toggle_ads)
	_hud.reload_pressed.connect(_start_reload)
	_hud.sprint_toggled.connect(func(): _is_sprinting = not _is_sprinting)
	_hud.camera_mode_toggled.connect(_toggle_tpp_distance)
	_hud.back_to_lobby_pressed.connect(_on_exit_lobby)

	_select_slot(0)
	_update_tpp_camera(1.0)
	activate_camera()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _setup_sunlit_arena() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.20
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

	# Bright Sunlit Sudanese Desert Sky (no pitch-black sky!)
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.22, 0.48, 0.82)
	smat.sky_horizon_color = Color(0.96, 0.78, 0.56)
	smat.sky_curve = 0.16
	smat.ground_horizon_color = Color(0.86, 0.68, 0.48)
	smat.ground_bottom_color = Color(0.58, 0.42, 0.28)
	sky.sky_material = smat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0045
	env.fog_light_color = Color(0.92, 0.76, 0.58)
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	# Sunlit Desert Sand Ground
	var mat_sand := StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.90, 0.78, 0.62)
	mat_sand.roughness = 0.93
	if ResourceLoader.exists("res://textures/sand_red.png"):
		mat_sand.albedo_texture = load("res://textures/sand_red.png") as Texture2D
		mat_sand.uv1_scale = Vector3(32.0, 32.0, 1.0)
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new(); gm.size = Vector2(200.0, 200.0)
	ground.mesh = gm; ground.material_override = mat_sand
	add_child(ground)

	# Firing Range Concrete Barriers, Sandbags & Side Walls
	var mat_wall := StandardMaterial3D.new()
	mat_wall.albedo_color = Color(0.46, 0.43, 0.40)
	mat_wall.roughness = 0.88
	var mat_crate := StandardMaterial3D.new()
	mat_crate.albedo_color = Color(0.28, 0.34, 0.22)
	mat_crate.roughness = 0.84

	for wx in [-12.0, 0.0, 12.0]:
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(4.2, 1.25, 0.65)
		wall.mesh = bm; wall.material_override = mat_wall
		wall.position = Vector3(wx, 0.625, -8.5)
		add_child(wall)

	# Range Crates near player lane for tactical cover
	for cx in [-6.5, 6.5]:
		var crate := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(1.4, 1.1, 1.1)
		crate.mesh = cm; crate.material_override = mat_crate
		crate.position = Vector3(cx, 0.55, -2.0)
		add_child(crate)

	# Distant Desert Dunes behind the firing range
	var mat_rock := StandardMaterial3D.new()
	mat_rock.albedo_color = Color(0.62, 0.46, 0.32); mat_rock.roughness = 0.94
	for dx in [-38.0, -10.0, 20.0, 44.0]:
		var dune := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 1.5; sm.radial_segments = 14; sm.rings = 8
		dune.mesh = sm; dune.material_override = mat_rock
		dune.position = Vector3(dx, 2.0, -68.0)
		dune.scale = Vector3(22.0, 6.5, 14.0)
		add_child(dune)

func _setup_player() -> void:
	_player_root = Node3D.new()
	_player_root.position = Vector3(0.0, 0.0, 6.0)
	add_child(_player_root)

	_character = CombatCharacter.new()
	_player_root.add_child(_character)
	_character.setup_character()

	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.near = 0.1
	_camera.far = 320.0
	add_child(_camera)

	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.light_color = Color(1.0, 0.78, 0.35)
	_muzzle_flash_light.light_energy = 0.0
	_muzzle_flash_light.omni_range = 4.5
	add_child(_muzzle_flash_light)

func _spawn_training_targets() -> void:
	var positions: Array[Vector3] = [
		Vector3(-9.0, 0.0, -16.0),
		Vector3(0.0, 0.0, -18.0),
		Vector3(9.0, 0.0, -16.0),
		Vector3(-14.0, 0.0, -32.0),
		Vector3(4.0, 0.0, -36.0),
		Vector3(16.0, 0.0, -28.0)
	]
	for i in range(positions.size()):
		var root := Node3D.new()
		root.position = positions[i]
		add_child(root)

		var mat_body := StandardMaterial3D.new()
		mat_body.albedo_color = Color(0.74, 0.22, 0.16)
		mat_body.roughness = 0.58
		var body := MeshInstance3D.new()
		var bm := CapsuleMesh.new(); bm.radius = 0.32; bm.height = 1.35
		body.mesh = bm; body.material_override = mat_body; body.position = Vector3(0.0, 0.72, 0.0)
		root.add_child(body)

		var mat_vest := StandardMaterial3D.new()
		mat_vest.albedo_color = Color(0.18, 0.20, 0.22); mat_vest.roughness = 0.7
		var vest := MeshInstance3D.new()
		var vm := BoxMesh.new(); vm.size = Vector3(0.52, 0.56, 0.38)
		vest.mesh = vm; vest.material_override = mat_vest; vest.position = Vector3(0.0, 1.02, 0.0)
		root.add_child(vest)

		var mat_head := StandardMaterial3D.new()
		mat_head.albedo_color = Color(1.0, 0.80, 0.22)
		mat_head.roughness = 0.42
		var head := MeshInstance3D.new()
		var hm := SphereMesh.new(); hm.radius = 0.22; hm.height = 0.44
		head.mesh = hm; head.material_override = mat_head; head.position = Vector3(0.0, 1.62, 0.0)
		root.add_child(head)

		_targets.append({
			"node": root,
			"base_pos": positions[i],
			"hp": 100,
			"alive": true,
			"respawn_t": 0.0,
			"move_amp": 3.5 if i >= 3 else 0.0,
			"move_phase": float(i) * 1.4
		})

func _load_sfx() -> void:
	var sfx_dir := DirAccess.open("res://assets_drop/sfx")
	if sfx_dir == null:
		return
	sfx_dir.list_dir_begin()
	var fn: String = sfx_dir.get_next()
	while fn != "":
		if not sfx_dir.current_is_dir() and not fn.ends_with(".import"):
			var low: String = fn.to_lower()
			var full: String = "res://assets_drop/sfx/" + fn
			if low.ends_with(".mp3") or low.ends_with(".ogg") or low.ends_with(".wav"):
				var st: Resource = load(full)
				if st is AudioStream:
					if _sfx_shot == null and (low.contains("shot") or low.contains("gun") or low.contains("fire") or low.contains("ak")):
						_sfx_shot = AudioStreamPlayer.new(); _sfx_shot.stream = st as AudioStream; add_child(_sfx_shot)
					elif _sfx_reload == null and low.contains("reload"):
						_sfx_reload = AudioStreamPlayer.new(); _sfx_reload.stream = st as AudioStream; add_child(_sfx_reload)
		fn = sfx_dir.get_next()
	sfx_dir.list_dir_end()

func _select_slot(idx: int) -> void:
	if _weapons_runtime.is_empty():
		return
	_active_slot = clampi(idx, 0, _weapons_runtime.size() - 1)
	_reload_t = 0.0
	_character.is_reloading_pose = false
	_character.equip_slot(_active_slot)
	var is_sniper: bool = (_is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper")
	_hud.set_aim_state(_is_ads, is_sniper)
	_sync_hud()

func _toggle_ads() -> void:
	_is_ads = not _is_ads
	var is_sniper: bool = (_is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper")
	_hud.set_aim_state(_is_ads, is_sniper)

func _toggle_tpp_distance() -> void:
	_wide_tpp = not _wide_tpp
	_hud.show_toast("👁 منظور واسع (PUBG TPP)" if _wide_tpp else "👁 منظور تكتيكي (Free Fire TPP)")

func _start_reload() -> void:
	if _reload_t > 0.0 or _weapons_runtime.is_empty():
		return
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	if int(st["mag"]) >= int(w["mag"]) or int(st["res"]) <= 0:
		return
	_reload_t = float(w["reload"])
	_character.play_state("reload", true)
	if _sfx_reload != null:
		_sfx_reload.play()
	_sync_hud()

func _sync_hud() -> void:
	if _weapons_runtime.is_empty():
		return
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	_hud.update_weapon_ui(str(w["name"]), int(st["mag"]), int(st["res"]), _active_slot, _reload_t > 0.0)

func _on_exit_lobby() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	exit_to_lobby.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif kc == KEY_1: _select_slot(0)
		elif kc == KEY_2: _select_slot(1)
		elif kc == KEY_3: _select_slot(2)
		elif kc == KEY_4: _select_slot(3)
		elif kc == KEY_R: _start_reload()
		elif kc == KEY_V: _toggle_tpp_distance()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			else:
				_fire_held = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_toggle_ads()
	elif event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = 0.0020 if _is_ads else 0.0036
		_yaw -= mm.relative.x * sens
		_pitch = clampf(_pitch - mm.relative.y * sens, -0.60, 0.50)

func _update_tpp_camera(delta: float) -> void:
	var eff_pitch: float = clampf(_pitch + _recoil_pitch, -0.62, 0.62)
	var is_sniper_scope: bool = (_is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper")

	# Hide player mesh only inside 6x sniper scope so it never clips the lens!
	_character.visible = not is_sniper_scope

	var target_fov: float = 16.0 if is_sniper_scope else (44.0 if _is_ads else (66.0 if _wide_tpp else 62.0))
	_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 12.0))

	var cam_dist: float = 1.38 if _is_ads else (3.55 if _wide_tpp else 2.85)
	var shoulder_x: float = 0.44 if _is_ads else (0.56 if _wide_tpp else 0.52)
	var pivot_y: float = 1.52 if _is_ads else (1.54 if _wide_tpp else 1.48)

	var cam_basis := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, eff_pitch)
	var pivot: Vector3 = _player_root.position + Vector3(0.0, pivot_y, 0.0) + cam_basis.x * shoulder_x
	_camera.position = pivot + cam_basis.z * cam_dist
	_camera.look_at(pivot - cam_basis.z * 30.0, Vector3.UP)

func _process(delta: float) -> void:
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			var w: Dictionary = _weapons_runtime[_active_slot]
			var st: Dictionary = _ammo_state[_active_slot]
			var need: int = int(w["mag"]) - int(st["mag"])
			var take: int = mini(need, int(st["res"]))
			st["mag"] = int(st["mag"]) + take
			st["res"] = int(st["res"]) - take
			_character.is_reloading_pose = false
			_sync_hud()

	if _flash_t > 0.0:
		_flash_t -= delta
		_muzzle_flash_light.light_energy = 4.0 if _flash_t > 0.0 else 0.0

	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv.x += 1.0
	var sprinting: bool = (_is_sprinting or Input.is_key_pressed(KEY_SHIFT)) and not _is_ads and mv.length() > 0.1

	if mv.length() > 0.05:
		mv = mv.normalized()
		var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
		var spd: float = 6.8 if sprinting else (3.0 if _is_ads else 4.6)
		_player_root.position += (fwd * (-mv.y) + right * mv.x) * spd * delta
		_player_root.position.x = clampf(_player_root.position.x, -45.0, 45.0)
		_player_root.position.z = clampf(_player_root.position.z, -5.0, 35.0)

	_player_root.rotation.y = _yaw + PI

	if _reload_t <= 0.0:
		if _fire_held and _fire_cd > 0.0:
			_character.play_state("fire")
		elif mv.length() > 0.1:
			_character.play_state("run" if sprinting else "walk")
		else:
			_character.play_state("idle")

	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _fire_held and _fire_cd <= 0.0 and _reload_t <= 0.0:
		_fire_weapon()

	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(1.0, delta * 9.0))
	_update_tpp_camera(delta)

	var now_s: float = float(Time.get_ticks_msec()) * 0.001
	for t in _targets:
		var tnode: Node3D = t["node"] as Node3D
		if bool(t["alive"]):
			var amp: float = float(t["move_amp"])
			if amp > 0.0:
				var bp: Vector3 = t["base_pos"] as Vector3
				tnode.position.x = bp.x + sin(now_s * 1.4 + float(t["move_phase"])) * amp
		else:
			t["respawn_t"] = float(t["respawn_t"]) - delta
			if float(t["respawn_t"]) <= 0.0:
				t["alive"] = true
				t["hp"] = 100
				tnode.visible = true

	for i in range(_tracers.size() - 1, -1, -1):
		var tr: Dictionary = _tracers[i]
		tr["t"] = float(tr["t"]) - delta
		if float(tr["t"]) <= 0.0:
			var n: Node3D = tr["node"] as Node3D
			if is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)

func _fire_weapon() -> void:
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	if int(st["mag"]) <= 0:
		_start_reload()
		return
	st["mag"] = int(st["mag"]) - 1
	_fire_cd = 1.0 / float(w["rpm"])
	_recoil_pitch += float(w["recoil"])
	_character.play_state("fire", true)
	if _sfx_shot != null:
		_sfx_shot.play()
	_sync_hud()

	var cam_origin: Vector3 = _camera.global_position
	var cam_fwd: Vector3 = -_camera.global_transform.basis.z
	var muz: Vector3 = _character.get_muzzle_global_pos()
	_muzzle_flash_light.global_position = muz
	_flash_t = 0.05

	var pellets: int = int(w["pellets"])
	var spread: float = float(w["spread"]) * (0.35 if _is_ads else 1.0)
	var max_r: float = float(w["range"])
	var base_dmg: int = int(w["dmg"])

	for _p in range(pellets):
		var dir: Vector3 = (cam_fwd + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), 0.0)).normalized()
		var hit_pos: Vector3 = cam_origin + dir * max_r
		var best_t: float = max_r
		var hit_target: Dictionary = {}
		var is_head: bool = false

		for t in _targets:
			if not bool(t["alive"]):
				continue
			var tpos: Vector3 = (t["node"] as Node3D).global_position
			var h_dist: float = _ray_sphere(cam_origin, dir, tpos + Vector3(0.0, 1.62, 0.0), 0.28)
			if h_dist > 0.0 and h_dist < best_t:
				best_t = h_dist
				hit_target = t
				is_head = true
				hit_pos = cam_origin + dir * h_dist
			var b_dist: float = _ray_sphere(cam_origin, dir, tpos + Vector3(0.0, 0.92, 0.0), 0.45)
			if b_dist > 0.0 and b_dist < best_t:
				best_t = b_dist
				hit_target = t
				is_head = false
				hit_pos = cam_origin + dir * b_dist

		_spawn_tracer(muz, hit_pos)

		if not hit_target.is_empty():
			var final_dmg: int = int(round(float(base_dmg) * (2.5 if is_head else 1.0)))
			hit_target["hp"] = int(hit_target["hp"]) - final_dmg
			var killed: bool = int(hit_target["hp"]) <= 0
			if killed:
				hit_target["alive"] = false
				hit_target["respawn_t"] = 3.2
				(hit_target["node"] as Node3D).visible = false
			var scr: Vector2 = _camera.unproject_position(hit_pos)
			_hud.show_hit(scr, final_dmg, is_head, killed)

func _ray_sphere(ro: Vector3, rd: Vector3, center: Vector3, rad: float) -> float:
	var oc: Vector3 = ro - center
	var b: float = oc.dot(rd)
	var c: float = oc.dot(oc) - rad * rad
	var disc: float = b * b - c
	if disc < 0.0:
		return -1.0
	var t: float = -b - sqrt(disc)
	return t if t > 0.0 else -1.0

func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var dist: float = a.distance_to(b)
	if dist < 0.2:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014; cm.bottom_radius = 0.014; cm.height = dist
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.24)
	mat.emission_energy_multiplier = 3.2
	mi.material_override = mat
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_tracers.append({"node": mi, "t": 0.06})
