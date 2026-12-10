extends Node3D
class_name BattleRoyaleMatch

# ==================== HABOB PRO — STAGE 4: PUBG / FREE FIRE FULL BATTLE ROYALE ====================
# 1. 800m x 800m Western Sudan Terrain with Rolling Dunes + Asphalt Highway Network + 5 Named Towns
# 2. Cargo Plane Drop -> Press [F] to Skydive (Falling anim) -> Parachute Deployment -> Land Anywhere!
# 3. Drivable Vehicles from res://assets_drop/vehicles/ (Enter/Exit [F], Speedometer, Drift, Roadkill!)
# 4. 20 REAL Humanoid Animated Bots (Remy + Military Helmet & Vest + AK-47 + Walk/Run/Fire/Die!)
# 5. AirDrop Supply Crates with Red Smoke + Frag Grenades [G] + Crouch [C] + Full Map [M] + Sandstorm!

signal exit_to_lobby(rewards: Dictionary)
signal restart_match_requested(rewards: Dictionary)

enum PlayerPhase { IN_PLANE, SKYDIVING, PARACHUTING, ON_FOOT, IN_VEHICLE }

const CATEGORY_STATS: Dictionary = {
	"assault": {"dmg": 34, "rpm": 9.2, "mag": 30, "res": 120, "reload": 1.6, "range": 170.0, "pellets": 1, "spread": 0.014, "recoil": 0.022},
	"smg":     {"dmg": 24, "rpm": 12.0,"mag": 35, "res": 140, "reload": 1.4, "range": 120.0, "pellets": 1, "spread": 0.022, "recoil": 0.018},
	"pistol":  {"dmg": 48, "rpm": 2.8, "mag": 6,  "res": 48,  "reload": 1.5, "range": 100.0, "pellets": 1, "spread": 0.008, "recoil": 0.042},
	"shotgun": {"dmg": 22, "rpm": 1.4, "mag": 8,  "res": 32,  "reload": 2.0, "range": 52.0,  "pellets": 6, "spread": 0.055, "recoil": 0.065},
	"sniper":  {"dmg": 95, "rpm": 0.9, "mag": 5,  "res": 20,  "reload": 2.3, "range": 290.0, "pellets": 1, "spread": 0.002, "recoil": 0.085}
}

const BOT_NAMES: Array[String] = [
	"صقر دارفور", "أسد كردفان", "ذئب البطانة", "فارس النيل", "عاصفة الهبوب",
	"نسر جبل مرة", "بطل الفاشر", "شبح الأبيض", "رعد نيالا", "نمر كسلا",
	"قناص أم درمان", "صائد السراب", "سيف الصحراء", "برق الجزيرة", "حارس القوز",
	"عقرب كوستي", "صنديد سنار", "مقاتل دنقلا", "شجاع بورتسودان", "عقاب عطبرة"
]

const ZONE_PHASES: Array[Dictionary] = [
	{"wait": 55.0, "shrink": 34.0, "radius": 250.0, "dps": 1.8},
	{"wait": 46.0, "shrink": 30.0, "radius": 145.0, "dps": 4.0},
	{"wait": 38.0, "shrink": 26.0, "radius": 68.0,  "dps": 7.5},
	{"wait": 28.0, "shrink": 22.0, "radius": 10.0,  "dps": 13.0}
]

var _font: Font
var _hud: BattleRoyaleHUD
var _player_root: Node3D
var _character: CombatCharacter
var _parachute_node: Node3D
var _camera: Camera3D
var _muzzle_light: OmniLight3D
var _storm_wall: MeshInstance3D

# Cargo Plane state
var _plane_node: Node3D
var _plane_start: Vector3 = Vector3(-340.0, 175.0, -240.0)
var _plane_end: Vector3 = Vector3(340.0, 175.0, 240.0)
var _plane_t: float = 0.0
var _plane_active: bool = true

# Player state
var _phase: PlayerPhase = PlayerPhase.IN_PLANE
var _yaw: float = 0.0
var _pitch: float = -0.18
var _vel_y: float = 0.0
var _is_grounded: bool = false
var _is_ads: bool = false
var _is_sprinting: bool = false
var _is_crouched: bool = false
var _wide_tpp: bool = false
var _fire_held: bool = false
var _fire_cd: float = 0.0
var _reload_t: float = 0.0
var _recoil_pitch: float = 0.0
var _flash_t: float = 0.0

var _hp: float = 100.0
var _shield: float = 0.0
var _medkits: int = 0
var _grenades_left: int = 0
var _landed_elapsed_t: float = 0.0
var _healing_t: float = 0.0
var _player_alive: bool = true
var _match_over: bool = false
var _kills: int = 0
var _headshots: int = 0
var _rewards_earned: Dictionary = {}

var _active_slot: int = -1
var _owned_slots: Array[bool] = []
var _weapons_runtime: Array[Dictionary] = []
var _ammo_state: Array[Dictionary] = []

# Vehicles, Bots, Obstacles, Loot, AirDrops, Grenades
var _obstacles: Array[AABB] = []
var _vehicles: Array[Dictionary] = []
var _active_vehicle_idx: int = -1
var _bots: Array[Dictionary] = []
var _loots: Array[Dictionary] = []
var _death_crates: Array[Dictionary] = []
var _airdrops: Array[Dictionary] = []
var _loot_uid_seq: int = 1
var _nearby_loot_items: Array[Dictionary] = []
var _airdrop_cd: float = 42.0
var _active_grenades: Array[Dictionary] = []
var _tracers: Array[Dictionary] = []

# Shrinking Zone state
var _zone_center: Vector2 = Vector2.ZERO
var _zone_radius: float = 385.0
var _next_zone_center: Vector2 = Vector2.ZERO
var _next_zone_radius: float = 240.0
var _phase_idx: int = 0
var _phase_shrinking: bool = false
var _phase_timer: float = 55.0
var _shrink_start_r: float = 385.0
var _shrink_start_c: Vector2 = Vector2.ZERO
var _storm_tick_t: float = 0.0

var _sound: SoundEngine
var _online: OnlineManager
var _my_nickname: String = "أنت"
var _match_seed: int = 0
var _step_cd: float = 0.0
var _screech_cd: float = 0.0
var _net_sync_cd: float = 0.0
var _remote_players: Dictionary = {}

func setup(font: Font, onl: OnlineManager = null, nick: String = "أنت", seed_val: int = 0) -> void:
	_font = font
	_online = onl
	_my_nickname = nick if nick.strip_edges() != "" else "أنت"
	_match_seed = seed_val

func activate_camera() -> void:
	if _camera != null:
		_camera.make_current()

func _ready() -> void:
	if _match_seed != 0:
		seed(_match_seed)
	_sound = SoundEngine.new()
	add_child(_sound)
	# Random diagonal flight path across Western Sudan
	var ang: float = randf_range(0.0, TAU)
	var dir2 := Vector2(cos(ang), sin(ang))
	var perp2 := Vector2(-dir2.y, dir2.x) * randf_range(-70.0, 70.0)
	_plane_start = Vector3(perp2.x - dir2.x * 380.0, 175.0, perp2.y - dir2.y * 380.0)
	_plane_end   = Vector3(perp2.x + dir2.x * 380.0, 175.0, perp2.y + dir2.y * 380.0)
	_next_zone_center = Vector2(randf_range(-90.0, 90.0), randf_range(-90.0, 90.0))

	_setup_sunlit_sky()
	_build_800m_terrain_and_roads()
	_build_five_sudan_landmarks()
	_build_sandstorm_wall()
	_spawn_cargo_plane()
	_setup_player()
	_spawn_drivable_vehicles()
	_spawn_loot_pickups()
	_spawn_humanoid_bots()
	_setup_online_multiplayer()

	for sw in _character.slot_weapons:
		var cat: String = str(sw["category"])
		var base_s: Dictionary = (CATEGORY_STATS.get(cat, CATEGORY_STATS["assault"]) as Dictionary).duplicate()
		base_s["id"] = cat
		base_s["name"] = str(sw["name"])
		_weapons_runtime.append(base_s)
		_ammo_state.append({"mag": 0, "res": 0})
		_owned_slots.append(false)

	_hud = BattleRoyaleHUD.new()
	add_child(_hud)
	_hud.setup(_font)
	_hud.update_slot_labels(_weapons_runtime, _owned_slots)

	_hud.weapon_slot_selected.connect(_select_slot)
	_hud.fire_state_changed.connect(func(h: bool): _fire_held = h)
	_hud.ads_toggled.connect(_toggle_ads)
	_hud.reload_pressed.connect(_start_reload)
	_hud.sprint_toggled.connect(func(): _is_sprinting = not _is_sprinting)
	_hud.jump_pressed.connect(_on_jump_or_chute)
	_hud.crouch_toggled.connect(_toggle_crouch)
	_hud.grenade_pressed.connect(_throw_grenade)
	_hud.interact_pressed.connect(_on_interact_f)
	_hud.medkit_pressed.connect(_start_medkit)
	_hud.camera_mode_toggled.connect(_toggle_tpp_distance)
	_hud.touch_look_dragged.connect(_on_touch_look_dragged)
	_hud.loot_item_clicked.connect(_pickup_loot_by_uid)
	_hud.loot_take_all_pressed.connect(_pickup_all_nearby_loot)
	_hud.full_map_toggled.connect(func(): _toggle_full_map())
	_hud.back_to_lobby_pressed.connect(_on_exit_lobby)
	_hud.play_again_pressed.connect(_on_restart_match)

	_sync_hud()
	_enter_plane_phase()
	activate_camera()
	var start_msg: String = "🌐 معركة أونلاين بدأت (%d لاعبين + بوتات)! اضغط [F] للقفز" % (_remote_players.size() + 1) if (_online != null and _online.is_online_active) else "✈ اختر منطقة الهبوط واضغط [F] للقفز • [H] بوري داخل العربية"
	_hud.show_toast(start_msg)
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

# ==================== 1. TERRAIN HEIGHTFIELD + 800m ROADS + 5 LANDMARKS ====================
# Flat (y=0) on asphalt highways and inside all 5 towns so roads & buildings sit 100% flush;
# rolling golden sand dunes & desert ridges everywhere else!
func _terrain_height(x: float, z: float) -> float:
	var road_d: float = minf(absf(x), absf(z))
	var flat_factor: float = clampf((road_d - 12.0) / 26.0, 0.0, 1.0)

	# Flatten around the 5 major towns/landmarks
	var town_centers: Array[Vector2] = [
		Vector2(0.0, -145.0), Vector2(185.0, 0.0), Vector2(-180.0, 0.0),
		Vector2(0.0, 0.0), Vector2(0.0, 175.0)
	]
	var p2 := Vector2(x, z)
	for tc in town_centers:
		var td: float = p2.distance_to(tc)
		var tf: float = clampf((td - 48.0) / 30.0, 0.0, 1.0)
		flat_factor = minf(flat_factor, tf)

	if flat_factor <= 0.001:
		return 0.0

	var dunes: float = (sin(x * 0.022) * cos(z * 0.020) * 5.2
		+ sin((x + z) * 0.014) * 3.8
		+ cos(x * 0.045 - z * 0.032) * 1.4)
	return maxf(0.0, dunes + 3.5) * flat_factor

func _setup_sunlit_sky() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34.0, -40.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.22
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 100.0
	add_child(sun)

	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.18, 0.46, 0.84)
	smat.sky_horizon_color = Color(0.96, 0.76, 0.52)
	smat.sky_curve = 0.16
	smat.ground_horizon_color = Color(0.84, 0.65, 0.45)
	smat.ground_bottom_color = Color(0.54, 0.38, 0.24)
	sky.sky_material = smat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0018
	env.fog_light_color = Color(0.92, 0.76, 0.56)
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

func _build_800m_terrain_and_roads() -> void:
	# 1. Build 800m x 800m rolling desert mesh using SurfaceTool (64x64 grid = fast & crisp!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 64
	var half: float = 420.0
	var step: float = (half * 2.0) / float(segs)

	for ix in range(segs):
		var x0: float = -half + float(ix) * step
		var x1: float = x0 + step
		for iz in range(segs):
			var z0: float = -half + float(iz) * step
			var z1: float = z0 + step
			var p00 := Vector3(x0, _terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, _terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, _terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, _terrain_height(x1, z1), z1)
			var uv00 := Vector2(x0 * 0.08, z0 * 0.08)
			var uv10 := Vector2(x1 * 0.08, z0 * 0.08)
			var uv01 := Vector2(x0 * 0.08, z1 * 0.08)
			var uv11 := Vector2(x1 * 0.08, z1 * 0.08)

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = st.commit()
	var mat_sand := StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.90, 0.77, 0.60); mat_sand.roughness = 0.94
	if ResourceLoader.exists("res://textures/sand_red.png"):
		mat_sand.albedo_texture = load("res://textures/sand_red.png") as Texture2D
	terrain.material_override = mat_sand
	add_child(terrain)

	# 2. Asphalt Highway Network (North-South + East-West + Yellow Center Dashes!)
	var mat_asphalt := StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.16, 0.17, 0.19); mat_asphalt.roughness = 0.85
	var mat_line := StandardMaterial3D.new()
	mat_line.albedo_color = Color(0.95, 0.78, 0.22); mat_line.roughness = 0.7

	var road_ns := MeshInstance3D.new()
	var rns_m := BoxMesh.new(); rns_m.size = Vector3(13.0, 0.10, 760.0)
	road_ns.mesh = rns_m; road_ns.material_override = mat_asphalt; road_ns.position = Vector3(0.0, 0.03, 0.0)
	add_child(road_ns)

	var road_ew := MeshInstance3D.new()
	var rew_m := BoxMesh.new(); rew_m.size = Vector3(760.0, 0.10, 13.0)
	road_ew.mesh = rew_m; road_ew.material_override = mat_asphalt; road_ew.position = Vector3(0.0, 0.035, 0.0)
	add_child(road_ew)

	# Dashed yellow highway lane stripes
	for d in range(-350, 360, 18):
		if abs(d) < 12: continue
		var d1 := MeshInstance3D.new()
		var dm1 := BoxMesh.new(); dm1.size = Vector3(0.32, 0.02, 7.0)
		d1.mesh = dm1; d1.material_override = mat_line; d1.position = Vector3(0.0, 0.09, float(d))
		add_child(d1)

		var d2 := MeshInstance3D.new()
		var dm2 := BoxMesh.new(); dm2.size = Vector3(7.0, 0.02, 0.32)
		d2.mesh = dm2; d2.material_override = mat_line; d2.position = Vector3(float(d), 0.095, 0.0)
		add_child(d2)

func _build_five_sudan_landmarks() -> void:
	var mat_mud := StandardMaterial3D.new()
	mat_mud.albedo_color = Color(0.78, 0.58, 0.42); mat_mud.roughness = 0.92
	if ResourceLoader.exists("res://textures/mud_wall.png"):
		mat_mud.albedo_texture = load("res://textures/mud_wall.png") as Texture2D
		mat_mud.uv1_scale = Vector3(2.0, 1.5, 1.0)
	var mat_conc := StandardMaterial3D.new()
	mat_conc.albedo_color = Color(0.44, 0.42, 0.40); mat_conc.roughness = 0.86
	var mat_crate := StandardMaterial3D.new()
	mat_crate.albedo_color = Color(0.25, 0.34, 0.20); mat_crate.roughness = 0.82
	var mat_red := StandardMaterial3D.new()
	mat_red.albedo_color = Color(0.60, 0.22, 0.16); mat_red.roughness = 0.65
	var mat_blue := StandardMaterial3D.new()
	mat_blue.albedo_color = Color(0.18, 0.32, 0.50); mat_blue.roughness = 0.65
	var mat_bark := StandardMaterial3D.new()
	mat_bark.albedo_color = Color(0.46, 0.36, 0.28); mat_bark.roughness = 0.95
	var mat_leaf := StandardMaterial3D.new()
	mat_leaf.albedo_color = Color(0.22, 0.38, 0.16); mat_leaf.roughness = 0.88
	var mat_rock := StandardMaterial3D.new()
	mat_rock.albedo_color = Color(0.54, 0.40, 0.28); mat_rock.roughness = 0.92
	if ResourceLoader.exists("res://textures/rock_desert.png"):
		mat_rock.albedo_texture = load("res://textures/rock_desert.png") as Texture2D

	# 1. الفاشر — المدينة (Center North: 0, -145)
	for hc in [Vector3(-22, 0, -135), Vector3(22, 0, -135), Vector3(-24, 0, -162), Vector3(24, 0, -162), Vector3(0, 0, -178)]:
		_build_enterable_building(hc, 10.0, 8.6, 3.6, mat_mud, mat_conc)
	_add_solid_box(Vector3(7.0, 1.3, 0.6), Vector3(-11, 0.65, -148), mat_conc)
	_add_solid_box(Vector3(7.0, 1.3, 0.6), Vector3(11, 0.65, -148), mat_conc)

	# 2. المطار العسكري (East: 185, 0)
	var tarmac := MeshInstance3D.new()
	var tm := BoxMesh.new(); tm.size = Vector3(72.0, 0.12, 58.0)
	tarmac.mesh = tm; tarmac.material_override = mat_conc; tarmac.position = Vector3(185, 0.05, 0)
	add_child(tarmac)
	_build_enterable_building(Vector3(198, 0, -18), 16.0, 12.0, 5.2, mat_conc, mat_blue)
	_build_enterable_building(Vector3(198, 0, 18), 16.0, 12.0, 5.2, mat_conc, mat_red)
	_add_solid_box(Vector3(6.5, 2.7, 2.6), Vector3(166, 1.35, -14), mat_red)
	_add_solid_box(Vector3(6.5, 2.7, 2.6), Vector3(166, 1.35, 14), mat_blue)
	_add_solid_box(Vector3(2.6, 2.7, 6.5), Vector3(178, 1.35, 0), mat_crate)

	# 3. واحة التبلدي (West: -180, 0)
	var mat_water := StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.14, 0.46, 0.56); mat_water.roughness = 0.15; mat_water.metallic = 0.3
	var pond := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 18.0; pm.bottom_radius = 18.5; pm.height = 0.08; pm.radial_segments = 24
	pond.mesh = pm; pond.material_override = mat_water; pond.position = Vector3(-180, 0.04, 12)
	add_child(pond)
	for bp in [Vector3(-162, 0, 16), Vector3(-198, 0, 18), Vector3(-185, 0, 34), Vector3(-164, 0, -14), Vector3(-198, 0, -16), Vector3(-130, 0, -30), Vector3(-125, 0, 42)]:
		_build_baobab_tree(bp, mat_bark, mat_leaf)
	_build_enterable_building(Vector3(-180, 0, -24), 9.5, 8.0, 3.4, mat_mud, mat_conc)

	# 4. محطة الوقود وتقاطع الطرق السريع (Center: 0, 0)
	_build_enterable_building(Vector3(22, 0, -22), 11.0, 8.0, 3.8, mat_conc, mat_red)
	_add_solid_box(Vector3(10.0, 0.45, 7.0), Vector3(-20, 4.2, -20), mat_red) # Canopy roof
	for px in [-24.0, -16.0]:
		for pz in [-22.5, -17.5]:
			_add_solid_box(Vector3(0.55, 4.2, 0.55), Vector3(px, 2.1, pz), mat_conc)
	_add_solid_box(Vector3(1.5, 1.4, 1.0), Vector3(-20, 0.7, -20), mat_blue) # Fuel pump
	_add_solid_box(Vector3(6.5, 2.6, 2.6), Vector3(22, 1.3, 20), mat_crate)

	# 5. جبل مرة الصخري (South: 0, 175)
	_build_enterable_building(Vector3(0, 0, 178), 11.0, 9.0, 3.6, mat_conc, mat_crate)
	for rk in [
		[Vector3(-24, 2.2, 165), Vector3(8, 4.4, 7)], [Vector3(26, 2.5, 168), Vector3(9, 5.0, 7)],
		[Vector3(-18, 2.0, 195), Vector3(7, 4.0, 6)], [Vector3(20, 2.4, 196), Vector3(8, 4.8, 7)]
	]:
		_add_solid_box(rk[1] as Vector3, rk[0] as Vector3, mat_rock)

	# Scattered tactical cover boulders & baobabs across open desert
	for i in range(28):
		var ang: float = float(i) * 2.39996
		var rad: float = 55.0 + float(i) * 10.5
		var rx: float = cos(ang) * rad
		var rz: float = sin(ang) * rad
		if minf(absf(rx), absf(rz)) < 16.0:
			continue
		var gy: float = _terrain_height(rx, rz)
		if (i % 3) == 0:
			_build_baobab_tree(Vector3(rx, gy, rz), mat_bark, mat_leaf)
		else:
			_add_solid_box(Vector3(4.2, 2.6, 3.6), Vector3(rx, gy + 1.1, rz), mat_rock)

func _build_enterable_building(center: Vector3, w: float, d: float, h: float, mat_wall: Material, mat_roof: Material) -> void:
	var t: float = 0.45
	var y0: float = center.y
	_add_solid_box(Vector3(w, h, t), Vector3(center.x, y0 + h * 0.5, center.z - d * 0.5), mat_wall)
	_add_solid_box(Vector3(t, h, d), Vector3(center.x - w * 0.5, y0 + h * 0.5, center.z), mat_wall)
	_add_solid_box(Vector3(t, h, d), Vector3(center.x + w * 0.5, y0 + h * 0.5, center.z), mat_wall)
	var seg_w: float = (w - 3.0) * 0.5
	_add_solid_box(Vector3(seg_w, h, t), Vector3(center.x - (w * 0.5 - seg_w * 0.5), y0 + h * 0.5, center.z + d * 0.5), mat_wall)
	_add_solid_box(Vector3(seg_w, h, t), Vector3(center.x + (w * 0.5 - seg_w * 0.5), y0 + h * 0.5, center.z + d * 0.5), mat_wall)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new(); rm.size = Vector3(w + 0.4, 0.30, d + 0.4)
	roof.mesh = rm; roof.material_override = mat_roof; roof.position = Vector3(center.x, y0 + h + 0.15, center.z)
	add_child(roof)

func _build_baobab_tree(pos: Vector3, mat_bark: Material, mat_leaf: Material) -> void:
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new(); tm.top_radius = 1.05; tm.bottom_radius = 1.55; tm.height = 5.6; tm.radial_segments = 10
	trunk.mesh = tm; trunk.material_override = mat_bark; trunk.position = pos + Vector3(0.0, 2.6, 0.0)
	add_child(trunk)
	_obstacles.append(AABB(pos + Vector3(-1.3, 0.0, -1.3), Vector3(2.6, 5.6, 2.6)))
	for off in [Vector3(0.0, 5.8, 0.0), Vector3(1.8, 5.2, 0.9), Vector3(-1.6, 5.3, -1.0)]:
		var can := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 2.6; sm.height = 3.2; sm.radial_segments = 9; sm.rings = 5
		can.mesh = sm; can.material_override = mat_leaf; can.position = pos + off
		add_child(can)

func _add_solid_box(sz: Vector3, center: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat; mi.position = center
	add_child(mi)
	_obstacles.append(AABB(center - sz * 0.5, sz))

func _build_sandstorm_wall() -> void:
	_storm_wall = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 190.0; cm.radial_segments = 48
	cm.cap_top = false; cm.cap_bottom = false
	_storm_wall.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.48, 0.10, 0.25)
	smat.emission_enabled = true; smat.emission = Color(0.96, 0.44, 0.08); smat.emission_energy_multiplier = 1.2
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_storm_wall.material_override = smat
	add_child(_storm_wall)
	_sync_storm_wall()

func _sync_storm_wall() -> void:
	if _storm_wall != null:
		_storm_wall.position = Vector3(_zone_center.x, 95.0, _zone_center.y)
		_storm_wall.scale = Vector3(_zone_radius, 1.0, _zone_radius)

# ==================== 2. CARGO PLANE + PARACHUTE AUTO-LOADER ====================
func _spawn_cargo_plane() -> void:
	_plane_node = Node3D.new()
	_plane_node.position = _plane_start
	add_child(_plane_node)

	var p_files: Array[String] = _find_files_in("res://assets_drop/plane", ["glb", "gltf", "fbx"])
	var plane_path: String = ""
	for pf in p_files:
		var low: String = pf.get_file().to_lower()
		if not low.contains("chute") and not low.contains("para"):
			plane_path = pf
			break

	var loaded_ok: bool = false
	if plane_path != "":
		var sc: Resource = load(plane_path)
		if sc is PackedScene:
			var inst: Node3D = (sc as PackedScene).instantiate() as Node3D
			_plane_node.add_child(inst)
			var aabb: AABB = _get_node_aabb(inst, Transform3D.IDENTITY)
			var max_d: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
			if max_d > 0.05:
				var s: float = 20.0 / max_d
				inst.scale = Vector3.ONE * s
				# glTF planes face +Z, whereas Godot look_at() faces -Z -> rotate 180 deg!
				inst.rotation.y = PI
			loaded_ok = true

	if not loaded_ok:
		var m_body := StandardMaterial3D.new(); m_body.albedo_color = Color(0.28, 0.34, 0.26); m_body.roughness = 0.55
		var m_wing := StandardMaterial3D.new(); m_wing.albedo_color = Color(0.22, 0.26, 0.22); m_wing.roughness = 0.6
		var fuse := MeshInstance3D.new(); var fm := CylinderMesh.new(); fm.top_radius = 1.7; fm.bottom_radius = 1.9; fm.height = 17.0
		fuse.mesh = fm; fuse.material_override = m_body; fuse.rotation_degrees = Vector3(90, 0, 0); _plane_node.add_child(fuse)
		var wings := MeshInstance3D.new(); var wm := BoxMesh.new(); wm.size = Vector3(24.0, 0.45, 3.8)
		wings.mesh = wm; wings.material_override = m_wing; wings.position = Vector3(0, 0.7, -1.0); _plane_node.add_child(wings)
		var tail := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(0.5, 4.6, 3.0)
		tail.mesh = tm; tail.material_override = m_wing; tail.position = Vector3(0, 2.4, 7.2); _plane_node.add_child(tail)

	_plane_node.look_at(_plane_end, Vector3.UP)

func _build_parachute_attachment() -> Node3D:
	var wrap := Node3D.new()
	wrap.position = Vector3(0.0, 1.85, 0.0)
	wrap.visible = false

	var p_files: Array[String] = _find_files_in("res://assets_drop/plane", ["glb", "gltf", "fbx"])
	var chute_path: String = ""
	for pf in p_files:
		var low: String = pf.get_file().to_lower()
		if low.contains("chute") or low.contains("para"):
			chute_path = pf
			break

	var loaded_ok: bool = false
	if chute_path != "":
		var sc: Resource = load(chute_path)
		if sc is PackedScene:
			var inst: Node3D = (sc as PackedScene).instantiate() as Node3D
			wrap.add_child(inst)
			var aabb: AABB = _get_node_aabb(inst, Transform3D.IDENTITY)
			var max_d: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
			if max_d > 0.05:
				var s: float = 3.6 / max_d
				inst.scale = Vector3.ONE * s
				inst.position.y = -aabb.position.y * s
			loaded_ok = true

	if not loaded_ok:
		var m_can := StandardMaterial3D.new(); m_can.albedo_color = Color(0.92, 0.42, 0.10); m_can.roughness = 0.7
		var can := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 1.9; sm.height = 1.4; sm.radial_segments = 16; sm.rings = 8
		can.mesh = sm; can.material_override = m_can; can.position = Vector3(0.0, 2.0, 0.0)
		wrap.add_child(can)
		var m_rope := StandardMaterial3D.new(); m_rope.albedo_color = Color(0.85, 0.85, 0.85)
		for sx in [-0.9, 0.9]:
			var r := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.018; cm.bottom_radius = 0.018; cm.height = 2.1
			r.mesh = cm; r.material_override = m_rope; r.position = Vector3(sx * 0.55, 1.0, 0.0)
			r.rotation_degrees = Vector3(0.0, 0.0, -24.0 if sx > 0 else 24.0)
			wrap.add_child(r)
	return wrap

# ==================== 3. DRIVABLE VEHICLES AUTO-LOADER ====================
func _spawn_drivable_vehicles() -> void:
	var v_files: Array[String] = _find_files_in("res://assets_drop/vehicles", ["glb", "gltf", "fbx"])
	var spawn_spots: Array[Array] = [
		[Vector3(8.5, 0, -45.0), 0.0],     # Highway North
		[Vector3(-8.5, 0, 52.0), PI],      # Highway South
		[Vector3(65.0, 0, 8.5), -PI * 0.5],# Highway East
		[Vector3(-72.0, 0, -8.5), PI * 0.5],# Highway West
		[Vector3(154.0, 0, -8.0), 0.4],    # Military Airbase
		[Vector3(-156.0, 0, -8.0), -0.6],  # Baobab Oasis
		[Vector3(12.0, 0, -124.0), 1.2],   # Al-Fashir Town
		[Vector3(-12.0, 0, 154.0), -0.8]   # Jebel Marra
	]

	for i in range(spawn_spots.size()):
		var sp: Vector3 = spawn_spots[i][0] as Vector3
		sp.y = _terrain_height(sp.x, sp.z)
		var ry: float = float(spawn_spots[i][1])

		var root := Node3D.new()
		root.position = sp
		root.rotation.y = ry
		add_child(root)

		var loaded_ok: bool = false
		if not v_files.is_empty():
			var vf: String = v_files[i % v_files.size()]
			var sc: Resource = load(vf)
			if sc is PackedScene:
				var inst: Node3D = (sc as PackedScene).instantiate() as Node3D
				var pivot := Node3D.new()
				root.add_child(pivot)
				pivot.add_child(inst)
				var aabb: AABB = _get_node_aabb(inst, Transform3D.IDENTITY)
				var max_d: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
				if max_d > 0.05:
					var s: float = 4.6 / max_d
					inst.scale = Vector3.ONE * s
					inst.position = Vector3(
						-(aabb.position.x + aabb.size.x * 0.5) * s,
						-aabb.position.y * s,
						-(aabb.position.z + aabb.size.z * 0.5) * s
					)
					# glTF vehicles face +Z (or +X), whereas Godot forward is -Z -> flip 180 deg!
					if aabb.size.x > aabb.size.z * 1.15:
						pivot.rotation.y = -PI * 0.5
					else:
						pivot.rotation.y = PI
					loaded_ok = true

		if not loaded_ok:
			_build_fallback_hilux(root)

		_vehicles.append({
			"node": root,
			"speed": 0.0,
			"yaw": ry,
			"name": "مركبة دفع رباعي #%d" % (i + 1)
		})

func _build_fallback_hilux(root: Node3D) -> void:
	var m_body := StandardMaterial3D.new(); m_body.albedo_color = Color(0.74, 0.64, 0.44); m_body.roughness = 0.55; m_body.metallic = 0.3
	var m_cab := StandardMaterial3D.new(); m_cab.albedo_color = Color(0.14, 0.18, 0.22); m_cab.roughness = 0.2
	var m_tire := StandardMaterial3D.new(); m_tire.albedo_color = Color(0.08, 0.08, 0.09); m_tire.roughness = 0.9
	var chas := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2.05, 0.72, 4.6)
	chas.mesh = bm; chas.material_override = m_body; chas.position = Vector3(0, 0.72, 0); root.add_child(chas)
	var cab := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(1.88, 0.78, 1.9)
	cab.mesh = cm; cab.material_override = m_cab; cab.position = Vector3(0, 1.44, -0.35); root.add_child(cab)
	for wx in [-1.02, 1.02]:
		for wz in [-1.45, 1.45]:
			var wh := MeshInstance3D.new(); var wm := CylinderMesh.new(); wm.top_radius = 0.42; wm.bottom_radius = 0.42; wm.height = 0.32
			wh.mesh = wm; wh.material_override = m_tire; wh.position = Vector3(wx, 0.42, wz); wh.rotation_degrees = Vector3(0, 0, 90)
			root.add_child(wh)

# ==================== 4. PLAYER + 20 REAL HUMANOID ANIMATED BOTS ====================
func _setup_player() -> void:
	_player_root = Node3D.new()
	_player_root.position = _plane_start
	add_child(_player_root)

	_character = CombatCharacter.new()
	_player_root.add_child(_character)
	_character.setup_character()

	_parachute_node = _build_parachute_attachment()
	_player_root.add_child(_parachute_node)

	_camera = Camera3D.new()
	_camera.fov = 64.0; _camera.near = 0.1; _camera.far = 650.0
	add_child(_camera)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.35)
	_muzzle_light.light_energy = 0.0; _muzzle_light.omni_range = 5.0
	add_child(_muzzle_light)

func _spawn_humanoid_bots() -> void:
	var helmet_cols: Array[Color] = [
		Color(0.20, 0.25, 0.18), Color(0.16, 0.17, 0.20),
		Color(0.42, 0.34, 0.22), Color(0.26, 0.22, 0.18)
	]
	var vest_cols: Array[Color] = [
		Color(0.14, 0.16, 0.14), Color(0.22, 0.20, 0.16),
		Color(0.12, 0.14, 0.18), Color(0.28, 0.24, 0.18)
	]

	for i in range(20):
		# Golden-angle wide distribution across the 800x800m map so bots do NOT clump & wipe out early!
		var ang_b: float = float(i) * 2.39996 + randf_range(-0.18, 0.18)
		var rad_b: float = 95.0 + float(i) * 11.5 + randf_range(-12.0, 12.0)
		var bx: float = clampf(cos(ang_b) * rad_b, -320.0, 320.0)
		var bz: float = clampf(sin(ang_b) * rad_b, -320.0, 320.0)
		var pos := Vector3(bx, _terrain_height(bx, bz), bz)
		pos = _resolve_world_collision(pos, 0.48)

		var root := Node3D.new()
		root.position = pos
		add_child(root)

		var bchar := CombatCharacter.new()
		root.add_child(bchar)
		bchar.setup_as_bot(helmet_cols[i % helmet_cols.size()], vest_cols[i % vest_cols.size()])

		_bots.append({
			"node": root,
			"char": bchar,
			"name": BOT_NAMES[i % BOT_NAMES.size()],
			"hp": 100,
			"alive": true,
			"fire_cd": randf_range(0.7, 2.2),
			"wander_dir": Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(),
			"wander_t": randf_range(2.5, 6.0),
			"spotted_t": 0.0,
			"heals_left": 1
		})

func _make_loot_spec(kind: String) -> Dictionary:
	_loot_uid_seq += 1
	var uid: String = "it_%d" % _loot_uid_seq
	match kind:
		"wpn_ak":
			return {"uid": uid, "kind": kind, "icon": "🔫", "name": "سلاح كلاش AK-47", "qty": "30+60", "tier": "rare"}
		"wpn_shotgun":
			return {"uid": uid, "kind": kind, "icon": "🔫", "name": "شوتقن M870", "qty": "8+24", "tier": "rare"}
		"wpn_sniper":
			return {"uid": uid, "kind": kind, "icon": "🎯", "name": "قناصة باريت .50", "qty": "5+15", "tier": "legendary"}
		"wpn_revolver":
			return {"uid": uid, "kind": kind, "icon": "🔫", "name": "مسدس ريفولفر .44", "qty": "6+24", "tier": "common"}
		"shield_lvl3":
			return {"uid": uid, "kind": kind, "icon": "🛡", "name": "درع ليفل 3 (أسطوري)", "qty": "+100", "tier": "legendary"}
		"ammo_sniper":
			return {"uid": uid, "kind": kind, "icon": "🎯", "name": "ذخيرة قناصة باريت .50", "qty": "×15", "tier": "legendary"}
		"ammo_rifle":
			return {"uid": uid, "kind": kind, "icon": "🔫", "name": "ذخيرة كلاش AK-47", "qty": "×60", "tier": "rare"}
		"medkit2":
			return {"uid": uid, "kind": kind, "icon": "🏥", "name": "حقيبة إسعافات أولية", "qty": "×2", "tier": "heal"}
		"medkit":
			return {"uid": uid, "kind": kind, "icon": "🏥", "name": "حقيبة إسعافات أولية", "qty": "×1", "tier": "heal"}
		"shield":
			return {"uid": uid, "kind": kind, "icon": "🛡", "name": "درع تكتيكي ليفل 2", "qty": "+50", "tier": "rare"}
		"grenade":
			return {"uid": uid, "kind": kind, "icon": "💣", "name": "قنابل يدوية متفجرة", "qty": "×2", "tier": "rare"}
		_:
			return {"uid": uid, "kind": "ammo", "icon": "🔫", "name": "صندوق ذخيرة شامل", "qty": "+مخزن", "tier": "common"}

func _spawn_loot_pickups() -> void:
	var anchors: Array[Vector2] = [
		Vector2(0, -145), Vector2(185, 0), Vector2(-180, 0), Vector2(0, 0), Vector2(0, 175)
	]
	# Abundant Weapons + Gear across every town so you quickly find a gun after landing!
	var kinds: Array[String] = [
		"wpn_ak", "wpn_shotgun", "wpn_revolver", "wpn_sniper",
		"shield", "medkit", "ammo", "grenade", "wpn_ak", "ammo_rifle"
	]
	for i in range(55):
		var a: Vector2 = anchors[i % anchors.size()]
		var lx: float = a.x + randf_range(-42.0, 42.0)
		var lz: float = a.y + randf_range(-42.0, 42.0)
		_create_loot_item(Vector3(lx, _terrain_height(lx, lz), lz), kinds[i % kinds.size()])

func _create_loot_item(pos: Vector3, kind: String) -> void:
	var root := Node3D.new()
	root.position = Vector3(pos.x, pos.y + 0.25, pos.z)
	add_child(root)
	var col: Color = Color(1.0, 0.56, 0.10) if kind.begins_with("wpn_") else (
		Color(0.22, 0.94, 0.40) if kind.begins_with("medkit") else (
		Color(0.25, 0.76, 1.0) if kind.begins_with("shield") else (
		Color(1.0, 0.30, 0.16) if kind == "grenade" else Color(1.0, 0.84, 0.26))))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 1.4
	var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.45, 0.30, 0.45)
	box.mesh = bm; box.material_override = mat; root.add_child(box)
	var spec: Dictionary = _make_loot_spec(kind)
	_loots.append({"node": root, "pos": pos, "item": spec, "active": true})

func _spawn_death_crate(pos: Vector3, victim_name: String) -> void:
	var root := Node3D.new()
	var gy: float = _terrain_height(pos.x, pos.z)
	root.position = Vector3(pos.x, gy, pos.z)
	add_child(root)

	var m_wood := StandardMaterial3D.new(); m_wood.albedo_color = Color(0.42, 0.28, 0.14); m_wood.roughness = 0.75
	var m_glow := StandardMaterial3D.new(); m_glow.albedo_color = Color(1.0, 0.78, 0.18); m_glow.emission_enabled = true; m_glow.emission = Color(1.0, 0.74, 0.16); m_glow.emission_energy_multiplier = 1.5
	var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.85, 0.52, 0.62)
	box.mesh = bm; box.material_override = m_wood; box.position = Vector3(0.0, 0.26, 0.0); root.add_child(box)
	var trim := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(0.90, 0.08, 0.66)
	trim.mesh = tm; trim.material_override = m_glow; trim.position = Vector3(0.0, 0.52, 0.0); root.add_child(trim)

	var w_drop: String = "wpn_ak" if randf() < 0.55 else ("wpn_shotgun" if randf() < 0.6 else "wpn_revolver")
	var items: Array[Dictionary] = [
		_make_loot_spec(w_drop),
		_make_loot_spec("medkit"),
		_make_loot_spec("ammo_rifle" if randf() < 0.5 else "ammo"),
		_make_loot_spec("shield" if randf() < 0.55 else "grenade")
	]
	_death_crates.append({
		"node": root, "pos": Vector3(pos.x, gy, pos.z),
		"title": "💀 صندوق غنائم: %s" % victim_name,
		"items": items, "active": true
	})

func _spawn_airdrop() -> void:
	var ang: float = randf_range(0.0, TAU)
	var dist: float = randf_range(12.0, maxf(25.0, _zone_radius * 0.55))
	var ax: float = clampf(_zone_center.x + cos(ang) * dist, -300.0, 300.0)
	var az: float = clampf(_zone_center.y + sin(ang) * dist, -300.0, 300.0)
	var gy: float = _terrain_height(ax, az)

	var root := Node3D.new()
	root.position = Vector3(ax, gy + 115.0, az)
	add_child(root)

	var m_crate := StandardMaterial3D.new(); m_crate.albedo_color = Color(0.78, 0.16, 0.14); m_crate.roughness = 0.5
	var m_top := StandardMaterial3D.new(); m_top.albedo_color = Color(0.14, 0.36, 0.68); m_top.roughness = 0.5
	var crate := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.5, 1.5, 1.5)
	crate.mesh = bm; crate.material_override = m_crate; crate.position = Vector3(0, 0.75, 0); root.add_child(crate)
	var top := MeshInstance3D.new(); var tm := BoxMesh.new(); tm.size = Vector3(1.6, 0.24, 1.6)
	top.mesh = tm; top.material_override = m_top; top.position = Vector3(0, 1.55, 0); root.add_child(top)

	# Tall Glowing Red Smoke Column visible across the 800m map!
	var smoke := MeshInstance3D.new()
	var sm := CylinderMesh.new(); sm.top_radius = 1.6; sm.bottom_radius = 0.35; sm.height = 68.0
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.18, 0.14, 0.32)
	smat.emission_enabled = true; smat.emission = Color(1.0, 0.20, 0.14); smat.emission_energy_multiplier = 1.5
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.mesh = sm; smoke.material_override = smat; smoke.position = Vector3(0, 35.0, 0)
	smoke.visible = false
	root.add_child(smoke)

	var ad_items: Array[Dictionary] = [
		_make_loot_spec("wpn_sniper"),
		_make_loot_spec("shield_lvl3"),
		_make_loot_spec("ammo_sniper"),
		_make_loot_spec("ammo_rifle"),
		_make_loot_spec("medkit2"),
		_make_loot_spec("grenade")
	]
	_airdrops.append({"node": root, "smoke": smoke, "ground_y": gy, "landed": false, "looted": false, "items": ad_items})
	_hud.show_toast("📦 تم إسقاط إمداد جوي (AirDrop)! اتبع الدخان الأحمر")

# ==================== 5. PHASE TRANSITIONS: PLANE -> SKYDIVE -> PARACHUTE -> ON_FOOT / VEHICLE ====================
func _enter_plane_phase() -> void:
	_phase = PlayerPhase.IN_PLANE
	_character.visible = false
	_character.set_weapon_stowed(true)
	_parachute_node.visible = false
	_hud.set_crosshair_hidden(true)

func _jump_from_plane() -> void:
	if _phase != PlayerPhase.IN_PLANE:
		return
	_phase = PlayerPhase.SKYDIVING
	_player_root.position = _plane_node.position + Vector3(0.0, -4.0, 0.0)
	_character.visible = true
	_character.set_weapon_stowed(true)
	_character.play_state("fall", true)
	_parachute_node.visible = false
	_hud.set_crosshair_hidden(true)
	_hud.show_toast("🪂 قفزت! وجّه الهبوط بـ WASD واضغط [F] لفتح المظلة مبكراً")

func _deploy_parachute() -> void:
	if _phase != PlayerPhase.SKYDIVING:
		return
	_phase = PlayerPhase.PARACHUTING
	_parachute_node.visible = true
	_character.play_state("parachute", true)
	if _sound != null: _sound.play_chute_open()
	_hud.show_toast("🪂 تم فتح المظلة — هبوط آمن!")

func _touchdown_on_ground(gy: float) -> void:
	_phase = PlayerPhase.ON_FOOT
	_player_root.position.y = gy
	_vel_y = 0.0
	_is_grounded = true
	_parachute_node.visible = false
	_character.rotation = Vector3.ZERO
	_character.set_weapon_stowed(_active_slot < 0)
	_character.play_state("idle", true)
	_hud.set_crosshair_hidden(false)
	_hud.set_telemetry("")
	_hud.set_prompt("")
	_hud.show_toast("🎒 وصلت الأرض بدون سلاح! ابحث عن الأسلحة والدرع في البيوت والصناديق")

func _find_nearest_vehicle(max_dist: float) -> int:
	var best_i: int = -1
	var best_d: float = max_dist
	for i in range(_vehicles.size()):
		var vn: Node3D = _vehicles[i]["node"] as Node3D
		var d: float = _player_root.position.distance_to(vn.position)
		if d < best_d:
			best_d = d; best_i = i
	return best_i

func _enter_vehicle(idx: int) -> void:
	_active_vehicle_idx = idx
	_phase = PlayerPhase.IN_VEHICLE
	_fire_held = false
	_is_ads = false
	_is_crouched = false
	_hud.set_aim_state(false, false)
	_hud.set_crosshair_hidden(true)
	_hud.set_vehicle_ui_mode(true)
	# Seat Remy cleanly inside the closed cabin (zero roof clipping!)
	_character.visible = false
	_character.set_weapon_stowed(true)
	_character.play_state("sit", true)
	if _sound != null: _sound.play_horn()
	_hud.show_toast("🚗 ركبت المركبة! W/S سرعة • A/D توجيه • Shift تيربو • H بوري • F نزول")

func _exit_vehicle() -> void:
	if _active_vehicle_idx < 0:
		return
	var v: Dictionary = _vehicles[_active_vehicle_idx]
	var vn: Node3D = v["node"] as Node3D
	v["speed"] = float(v["speed"]) * 0.25
	var side: Vector3 = vn.global_transform.basis.x * 2.5
	var exit_p: Vector3 = vn.position + side
	exit_p.y = _terrain_height(exit_p.x, exit_p.z)
	_player_root.position = _resolve_world_collision(exit_p, 0.45)
	_active_vehicle_idx = -1
	_phase = PlayerPhase.ON_FOOT
	_character.visible = true
	_character.rotation = Vector3.ZERO
	_character.set_weapon_stowed(_active_slot < 0)
	_character.play_state("idle", true)
	if _sound != null: _sound.update_vehicle_engine(false, 0.0, false)
	_hud.set_vehicle_ui_mode(false)
	_hud.set_crosshair_hidden(false)
	_hud.set_telemetry("")

# ==================== 6. INPUT & ACTIONS ====================
func _on_interact_f() -> void:
	if _match_over or not _player_alive:
		return
	if _phase == PlayerPhase.IN_PLANE:
		_jump_from_plane()
	elif _phase == PlayerPhase.SKYDIVING:
		_deploy_parachute()
	elif _phase == PlayerPhase.IN_VEHICLE:
		_exit_vehicle()
	elif _phase == PlayerPhase.ON_FOOT:
		var vi: int = _find_nearest_vehicle(4.8)
		if vi != -1:
			_enter_vehicle(vi)

func _on_jump_or_chute() -> void:
	if _match_over or not _player_alive:
		return
	if _phase == PlayerPhase.IN_PLANE:
		_jump_from_plane()
	elif _phase == PlayerPhase.SKYDIVING:
		_deploy_parachute()
	elif _phase == PlayerPhase.ON_FOOT and _is_grounded:
		_is_crouched = false
		_vel_y = 6.5
		_is_grounded = false

func _toggle_crouch() -> void:
	if _phase == PlayerPhase.ON_FOOT and _is_grounded and not _match_over:
		_is_crouched = not _is_crouched

func _toggle_full_map() -> void:
	var opened: bool = _hud.toggle_full_map()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if opened else Input.MOUSE_MODE_CAPTURED)

func _throw_grenade() -> void:
	if _phase != PlayerPhase.ON_FOOT or _match_over or not _player_alive:
		return
	if _grenades_left <= 0:
		_hud.show_toast("نفدت القنابل اليدوية!")
		return
	_grenades_left -= 1
	var gnode := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.28
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.22, 0.34, 0.18); gm.emission_enabled = true; gm.emission = Color(1.0, 0.35, 0.1); gm.emission_energy_multiplier = 0.8
	gnode.mesh = sm; gnode.material_override = gm
	gnode.position = _player_root.position + Vector3(0.0, 1.55, 0.0)
	add_child(gnode)
	var throw_dir: Vector3 = (-_camera.global_transform.basis.z + Vector3(0.0, 0.32, 0.0)).normalized()
	_active_grenades.append({"node": gnode, "vel": throw_dir * 24.0, "fuse": 2.1})
	_hud.show_toast("💣 تم رمي قنبلة يدوية!")

func _select_slot(idx: int) -> void:
	if _weapons_runtime.is_empty() or _match_over:
		return
	var clamped: int = clampi(idx, 0, _weapons_runtime.size() - 1)
	if clamped >= _owned_slots.size() or not _owned_slots[clamped]:
		_hud.show_toast("🔒 هذه الخانة فارغة — التقط السلاح من الخريطة أولاً!")
		return
	_active_slot = clamped
	_reload_t = 0.0
	_character.is_reloading_pose = false
	if _phase == PlayerPhase.ON_FOOT:
		_character.set_weapon_stowed(false)
	_character.equip_slot(_active_slot)
	var is_sniper: bool = (_is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper")
	_hud.set_aim_state(_is_ads, is_sniper)
	_sync_hud()

func _toggle_ads() -> void:
	if _match_over or _phase != PlayerPhase.ON_FOOT or _active_slot < 0:
		return
	_is_ads = not _is_ads
	var is_sniper: bool = (_is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper")
	_hud.set_aim_state(_is_ads, is_sniper)

func _toggle_tpp_distance() -> void:
	_wide_tpp = not _wide_tpp
	_hud.show_toast("👁 منظور واسع (PUBG)" if _wide_tpp else "👁 منظور تكتيكي (Free Fire)")

func _start_medkit() -> void:
	if _phase == PlayerPhase.IN_VEHICLE:
		if _sound != null: _sound.play_horn()
		return
	if _phase != PlayerPhase.ON_FOOT or _match_over or not _player_alive or _healing_t > 0.0:
		return
	if _medkits <= 0:
		_hud.show_toast("لا توجد حقائب إسعاف!")
		return
	if _hp >= 99.5:
		return
	_healing_t = 2.5
	if _sound != null: _sound.play_heal()
	_hud.show_toast("🏥 جاري استخدام الإسعافات الأولية...")

func _start_reload() -> void:
	if _phase != PlayerPhase.ON_FOOT or _reload_t > 0.0 or _weapons_runtime.is_empty() or _match_over or _active_slot < 0:
		return
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	if int(st["mag"]) >= int(w["mag"]) or int(st["res"]) <= 0:
		return
	_reload_t = float(w["reload"])
	_character.play_state("reload", true)
	if _sound != null:
		_sound.play_reload()
	_sync_hud()

func _sync_hud() -> void:
	if _weapons_runtime.is_empty(): return
	if _active_slot < 0:
		_hud.update_weapon_ui("بدون سلاح (ابحث عن لوت)", 0, 0, -1, false)
		return
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	_hud.update_weapon_ui(str(w["name"]), int(st["mag"]), int(st["res"]), _active_slot, _reload_t > 0.0)

func _on_exit_lobby() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	exit_to_lobby.emit(_rewards_earned)

func _on_restart_match() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	restart_match_requested.emit(_rewards_earned)

func _on_touch_look_dragged(rel: Vector2) -> void:
	if _match_over: return
	var sens: float = 0.0032 if _is_ads else 0.0058
	_yaw -= rel.x * sens
	_pitch = clampf(_pitch - rel.y * sens, -0.75, 0.52)

func _unhandled_input(event: InputEvent) -> void:
	if _match_over:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		elif kc == KEY_F: _on_interact_f()
		elif kc == KEY_E: _pickup_first_nearby_loot()
		elif kc == KEY_Q: _pickup_all_nearby_loot()
		elif kc == KEY_M: _toggle_full_map()
		elif kc == KEY_1: _select_slot(0)
		elif kc == KEY_2: _select_slot(1)
		elif kc == KEY_3: _select_slot(2)
		elif kc == KEY_4: _select_slot(3)
		elif kc == KEY_R: _start_reload()
		elif kc == KEY_V: _toggle_tpp_distance()
		elif kc == KEY_H: _start_medkit()
		elif kc == KEY_G: _throw_grenade()
		elif kc == KEY_C: _toggle_crouch()
		elif kc == KEY_SPACE: _on_jump_or_chute()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			elif _phase == PlayerPhase.ON_FOOT:
				_fire_held = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_toggle_ads()
	elif event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = 0.0020 if _is_ads else 0.0036
		_yaw -= mm.relative.x * sens
		_pitch = clampf(_pitch - mm.relative.y * sens, -0.75, 0.52)

# ==================== 7. MAIN SIMULATION LOOP ====================
func _process(delta: float) -> void:
	_update_tracers(delta)
	_update_grenades(delta)

	if _flash_t > 0.0:
		_flash_t -= delta
		_muzzle_light.light_energy = 4.2 if _flash_t > 0.0 else 0.0

	# Move Cargo Plane across the sky
	if _plane_active and _plane_node != null:
		_plane_t += delta / 28.0
		if _plane_t >= 1.0:
			if _phase == PlayerPhase.IN_PLANE:
				_jump_from_plane()
			_plane_active = false
			_plane_node.visible = false
		else:
			_plane_node.position = _plane_start.lerp(_plane_end, _plane_t)

	if _match_over:
		_update_camera(delta)
		return

	# AirDrop timer & falling physics
	_airdrop_cd -= delta
	if _airdrop_cd <= 0.0:
		_airdrop_cd = 52.0
		_spawn_airdrop()
	_update_airdrops(delta)

	# Phase-specific player controller
	match _phase:
		PlayerPhase.IN_PLANE:
			_player_root.position = _plane_node.position
			_hud.set_prompt("✈ اضغط [F] أو [Space] للقفز من الطيارة")
			_hud.set_telemetry("الارتفاع: 175m  •  اضغط [M] للخريطة")
		PlayerPhase.SKYDIVING:
			_process_airborne(delta, 24.0, 26.0)
			var gy: float = _terrain_height(_player_root.position.x, _player_root.position.z)
			var alt: float = maxf(0.0, _player_root.position.y - gy)
			_hud.set_prompt("🪂 اضغط [F] أو [Space] لفتح المظلة")
			_hud.set_telemetry("⬇ سقوط حر • الارتفاع: %dm" % int(alt))
			if alt <= 45.0:
				_deploy_parachute()
		PlayerPhase.PARACHUTING:
			_process_airborne(delta, 10.5, 16.0)
			var gy2: float = _terrain_height(_player_root.position.x, _player_root.position.z)
			var alt2: float = maxf(0.0, _player_root.position.y - gy2)
			_hud.set_prompt("")
			_hud.set_telemetry("🪂 بالمظلة • الارتفاع: %dm" % int(alt2))
			if alt2 <= 0.6:
				_touchdown_on_ground(gy2)
		PlayerPhase.ON_FOOT:
			_landed_elapsed_t += delta
			_process_on_foot(delta)
		PlayerPhase.IN_VEHICLE:
			_landed_elapsed_t += delta
			_process_vehicle_driving(delta)

	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(1.0, delta * 9.0))
	_update_camera(delta)
	_update_loot(delta)
	_update_sandstorm_zone(delta)
	_update_bots(delta)
	_update_remote_players(delta)
	_update_ambient_audio(delta)
	_update_hud_frame()

func _process_airborne(delta: float, fall_spd: float, horiz_spd: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv.x += 1.0
	if _hud.touch_move_vec.length() > 0.08:
		mv = _hud.touch_move_vec
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	if mv.length() > 0.05:
		mv = mv.normalized()
		_player_root.position += (fwd * (-mv.y) + right * mv.x) * horiz_spd * delta
	else:
		_player_root.position += fwd * (horiz_spd * 0.35) * delta
	var dive_boost: float = 1.45 if (_phase == PlayerPhase.SKYDIVING and mv.y < -0.3) else 1.0
	_player_root.position.y -= fall_spd * dive_boost * delta
	_player_root.position.x = clampf(_player_root.position.x, -380.0, 380.0)
	_player_root.position.z = clampf(_player_root.position.z, -380.0, 380.0)
	_player_root.rotation.y = _yaw + PI

	# Dynamic PUBG/Free Fire aerial posture: belly-down horizontal dive during Skydive, smooth sway under Parachute!
	if _phase == PlayerPhase.SKYDIVING:
		var want_x: float = deg_to_rad(72.0 if mv.y < -0.3 else 56.0)
		var want_z: float = deg_to_rad(-mv.x * 26.0)
		_character.rotation.x = lerpf(_character.rotation.x, want_x, minf(1.0, delta * 7.0))
		_character.rotation.z = lerpf(_character.rotation.z, want_z, minf(1.0, delta * 7.0))
		_character.play_state("fall")
	else:
		var want_x2: float = deg_to_rad(8.0 - mv.y * 10.0)
		var want_z2: float = deg_to_rad(-mv.x * 16.0)
		_character.rotation.x = lerpf(_character.rotation.x, want_x2, minf(1.0, delta * 6.0))
		_character.rotation.z = lerpf(_character.rotation.z, want_z2, minf(1.0, delta * 6.0))
		_character.play_state("parachute")

func _process_on_foot(delta: float) -> void:
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			var w: Dictionary = _weapons_runtime[_active_slot]
			var st: Dictionary = _ammo_state[_active_slot]
			var need: int = int(w["mag"]) - int(st["mag"])
			var take: int = mini(need, int(st["res"]))
			st["mag"] = int(st["mag"]) + take; st["res"] = int(st["res"]) - take
			_character.is_reloading_pose = false
			_sync_hud()

	if _healing_t > 0.0:
		_healing_t -= delta
		if _healing_t <= 0.0:
			_medkits = maxi(0, _medkits - 1)
			_hp = minf(100.0, _hp + 55.0)
			_hud.show_toast("✔ تمت استعادة الصحة (+55 HP)!")

	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mv.x += 1.0
	if _hud.touch_move_vec.length() > 0.08:
		mv = _hud.touch_move_vec
	elif _hud.touch_auto_sprint:
		mv = Vector2(0.0, -1.0)
	var sprinting: bool = (_is_sprinting or _hud.touch_auto_sprint or Input.is_key_pressed(KEY_SHIFT) or (_hud.touch_move_vec.y < -0.82)) and not _is_ads and not _is_crouched and _healing_t <= 0.0 and mv.length() > 0.1

	if mv.length() > 0.05:
		mv = mv.normalized()
		var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
		var spd: float = 2.4 if (_healing_t > 0.0 or _is_crouched) else (8.2 if sprinting else (3.4 if _is_ads else 5.4))
		var next_p: Vector3 = _player_root.position + (fwd * (-mv.y) + right * mv.x) * spd * delta
		next_p.x = clampf(next_p.x, -385.0, 385.0)
		next_p.z = clampf(next_p.z, -385.0, 385.0)
		next_p = _resolve_world_collision(next_p, 0.45)
		_player_root.position.x = next_p.x
		_player_root.position.z = next_p.z

	var gy: float = _terrain_height(_player_root.position.x, _player_root.position.z)
	if not _is_grounded or _vel_y != 0.0:
		_vel_y -= 16.5 * delta
		_player_root.position.y += _vel_y * delta
		if _player_root.position.y <= gy:
			_player_root.position.y = gy; _vel_y = 0.0; _is_grounded = true
	else:
		_player_root.position.y = lerpf(_player_root.position.y, gy, minf(1.0, delta * 18.0))

	_player_root.rotation.y = _yaw + PI

	if mv.length() > 0.1 and _is_grounded:
		_step_cd -= delta
		if _step_cd <= 0.0:
			if _sound != null: _sound.play_footstep(sprinting, _is_crouched)
			_step_cd = 0.28 if sprinting else (0.56 if _is_crouched else 0.42)
	else:
		_step_cd = 0.08
	if _reload_t <= 0.0:
		if _fire_held and _fire_cd > 0.0:
			_character.play_state("fire")
		elif _is_crouched and mv.length() <= 0.1:
			_character.play_state("crouch")
		elif mv.length() > 0.1:
			_character.play_state("run" if sprinting else "walk")
		else:
			_character.play_state("idle")

	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _fire_held and _fire_cd <= 0.0 and _reload_t <= 0.0:
		_healing_t = 0.0
		_fire_weapon()

	# Check vehicle enter prompt
	var near_v: int = _find_nearest_vehicle(4.8)
	_hud.set_prompt("🚗 اضغط [F] لقيادة المركبة" if near_v != -1 else "")
	_hud.set_telemetry("")

func _process_vehicle_driving(delta: float) -> void:
	if _active_vehicle_idx < 0:
		return
	var v: Dictionary = _vehicles[_active_vehicle_idx]
	var vn: Node3D = v["node"] as Node3D
	var spd: float = float(v["speed"])
	var vyaw: float = float(v["yaw"])

	var throttle: float = _hud.touch_veh_throttle
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): throttle += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle -= 1.0
	throttle = clampf(throttle, -1.0, 1.0)
	var steer: float = _hud.touch_veh_steer
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): steer -= 1.0
	steer = clampf(steer, -1.0, 1.0)

	var turbo: bool = (Input.is_key_pressed(KEY_SHIFT) or _hud.touch_veh_turbo) and throttle > 0.0
	var max_spd: float = 34.0 if turbo else 24.0
	if throttle > 0.0:
		spd = minf(max_spd, spd + (18.0 if turbo else 13.0) * delta)
	elif throttle < 0.0:
		spd = maxf(-10.0, spd - 16.0 * delta)
	else:
		spd = lerpf(spd, 0.0, minf(1.0, delta * 2.2))

	_screech_cd = maxf(0.0, _screech_cd - delta)
	if Input.is_key_pressed(KEY_SPACE) or _hud.touch_veh_brake:
		if absf(spd) > 10.0 and _screech_cd <= 0.0 and _sound != null:
			_sound.play_tire_screech()
			_screech_cd = 0.45
		spd = lerpf(spd, 0.0, minf(1.0, delta * 6.5))

	if absf(spd) > 0.4:
		var steer_dir: float = 1.0 if spd >= 0.0 else -1.0
		vyaw += steer * steer_dir * clampf(absf(spd) / 10.0, 0.35, 1.0) * 1.95 * delta

	var fwd := Vector3(-sin(vyaw), 0.0, -cos(vyaw))
	var next_p: Vector3 = vn.position + fwd * spd * delta
	next_p.x = clampf(next_p.x, -385.0, 385.0)
	next_p.z = clampf(next_p.z, -385.0, 385.0)
	var col_p: Vector3 = _resolve_world_collision(next_p, 1.85)
	if col_p.distance_to(next_p) > 0.08:
		spd *= -0.25 # Bounce gently off buildings/rocks!
	col_p.y = _terrain_height(col_p.x, col_p.z)

	vn.position = col_p
	vn.rotation.y = vyaw
	v["speed"] = spd
	v["yaw"] = vyaw

	# Seat Remy inside vehicle cabin
	_player_root.position = vn.position + Vector3(0.0, 0.20, 0.0)
	_player_root.rotation.y = vyaw + PI
	_yaw = lerpf(_yaw, vyaw, minf(1.0, delta * 4.0))

	# Roadkill check against enemy bots!
	if absf(spd) > 9.0:
		for b in _bots:
			if not bool(b["alive"]): continue
			var bn: Node3D = b["node"] as Node3D
			if bn.position.distance_to(vn.position) < 2.6:
				_eliminate_bot(b, "أنت (دهس 🚗)", true, false)
				_hud.show_toast("🚗 دهست %s بالمركبة!" % str(b["name"]))

	if _sound != null:
		_sound.update_vehicle_engine(true, absf(spd), turbo)
	var kmh: int = int(absf(spd) * 3.6)
	_hud.set_telemetry("🚗 السرعة: %d كم/س %s" % [kmh, "🔥 تيربو" if turbo else ""])
	_hud.set_prompt("[F] نزول  •  [H] بوري  •  [Space] فرامل")

func _update_camera(delta: float) -> void:
	if _phase == PlayerPhase.IN_PLANE:
		var back: Vector3 = (_plane_start - _plane_end).normalized()
		var target_cam: Vector3 = _plane_node.position + back * 28.0 + Vector3(0.0, 9.0, 0.0)
		_camera.position = _camera.position.lerp(target_cam, minf(1.0, delta * 6.0))
		_camera.fov = lerpf(_camera.fov, 68.0, minf(1.0, delta * 6.0))
		_camera.look_at(_plane_node.position, Vector3.UP)
		return

	if _phase == PlayerPhase.SKYDIVING or _phase == PlayerPhase.PARACHUTING:
		var dist_a: float = 5.2 if _phase == PlayerPhase.PARACHUTING else 4.2
		var cb_a := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, clampf(_pitch, -0.75, 0.35))
		var piv_a: Vector3 = _player_root.position + Vector3(0.0, 1.5, 0.0)
		_camera.position = _camera.position.lerp(piv_a + cb_a.z * dist_a + Vector3(0, 1.0, 0), minf(1.0, delta * 10.0))
		_camera.fov = lerpf(_camera.fov, 72.0 if _phase == PlayerPhase.SKYDIVING else 66.0, minf(1.0, delta * 6.0))
		_camera.look_at(piv_a, Vector3.UP)
		return

	if _phase == PlayerPhase.IN_VEHICLE and _active_vehicle_idx >= 0:
		var vn: Node3D = _vehicles[_active_vehicle_idx]["node"] as Node3D
		var cb_v := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, clampf(_pitch, -0.45, 0.15))
		var piv_v: Vector3 = vn.position + Vector3(0.0, 1.9, 0.0)
		_camera.position = _camera.position.lerp(piv_v + cb_v.z * 7.8 + Vector3(0.0, 1.4, 0.0), minf(1.0, delta * 9.0))
		_camera.fov = lerpf(_camera.fov, 70.0, minf(1.0, delta * 6.0))
		_camera.look_at(piv_v - cb_v.z * 14.0, Vector3.UP)
		return

	var eff_pitch: float = clampf(_pitch + _recoil_pitch, -0.62, 0.62)
	var is_sniper_scope: bool = (_active_slot >= 0 and _is_ads and str(_weapons_runtime[_active_slot]["id"]) == "sniper" and not _match_over)
	_character.visible = not is_sniper_scope

	var target_fov: float = 16.0 if is_sniper_scope else (44.0 if _is_ads else (66.0 if _wide_tpp else 62.0))
	_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, delta * 12.0))

	var cam_dist: float = 1.38 if _is_ads else (3.55 if _wide_tpp else 2.85)
	var shoulder_x: float = 0.44 if _is_ads else (0.56 if _wide_tpp else 0.52)
	var pivot_y: float = (1.12 if _is_crouched else 1.52) if _is_ads else (1.16 if _is_crouched else 1.48)

	var cam_basis := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, eff_pitch)
	var pivot: Vector3 = _player_root.position + Vector3(0.0, pivot_y, 0.0) + cam_basis.x * shoulder_x
	_camera.position = pivot + cam_basis.z * cam_dist
	_camera.look_at(pivot - cam_basis.z * 32.0, Vector3.UP)

# ==================== 8. COMBAT, GRENADES, AIRDROPS, ZONE & BOTS ====================
func _update_grenades(delta: float) -> void:
	for i in range(_active_grenades.size() - 1, -1, -1):
		var g: Dictionary = _active_grenades[i]
		var gn: Node3D = g["node"] as Node3D
		var vel: Vector3 = g["vel"] as Vector3
		vel.y -= 18.0 * delta
		gn.position += vel * delta
		var gy: float = _terrain_height(gn.position.x, gn.position.z) + 0.14
		if gn.position.y < gy:
			gn.position.y = gy
			vel.y = absf(vel.y) * 0.35
			vel.x *= 0.65; vel.z *= 0.65
		g["vel"] = vel
		g["fuse"] = float(g["fuse"]) - delta
		if float(g["fuse"]) <= 0.0:
			_explode_grenade(gn.position)
			gn.queue_free()
			_active_grenades.remove_at(i)

func _explode_grenade(pos: Vector3) -> void:
	# Bright fiery blast sphere visual
	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 4.2; sm.height = 8.4
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.45, 0.10, 0.65); bm.emission_enabled = true; bm.emission = Color(1.0, 0.55, 0.12); bm.emission_energy_multiplier = 4.0
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blast.mesh = sm; blast.material_override = bm; blast.position = pos
	add_child(blast)
	_tracers.append({"node": blast, "t": 0.22})
	if _sound != null:
		_sound.play_explosion(_player_root.position.distance_to(pos))

	for b in _bots:
		if not bool(b["alive"]): continue
		var bn: Node3D = b["node"] as Node3D
		var d: float = bn.position.distance_to(pos)
		if d < 10.0:
			var dmg: int = int(round(120.0 * (1.0 - d / 11.0)))
			b["hp"] = int(b["hp"]) - dmg
			if int(b["hp"]) <= 0:
				_eliminate_bot(b, "أنت (قنبلة 💣)", true, false)

func _update_airdrops(delta: float) -> void:
	for ad in _airdrops:
		if bool(ad["looted"]): continue
		var an: Node3D = ad["node"] as Node3D
		if not bool(ad["landed"]):
			an.position.y -= 14.0 * delta
			if an.position.y <= float(ad["ground_y"]):
				an.position.y = float(ad["ground_y"])
				ad["landed"] = true
				(ad["smoke"] as Node3D).visible = true

func _update_loot(delta: float) -> void:
	for l in _loots:
		if bool(l["active"]):
			(l["node"] as Node3D).rotation.y += delta * 1.8

	_nearby_loot_items.clear()
	if _phase != PlayerPhase.ON_FOOT or not _player_alive or _match_over:
		_hud.update_proximity_loot("", false, [])
		return

	var p2 := Vector2(_player_root.position.x, _player_root.position.z)
	var header_title: String = ""
	var is_airdrop_near: bool = false

	# 1. Highest priority: Landed AirDrop Crate within 4.2m!
	for ad in _airdrops:
		if bool(ad["looted"]) or not bool(ad["landed"]): continue
		var an: Node3D = ad["node"] as Node3D
		if p2.distance_to(Vector2(an.position.x, an.position.z)) < 4.2:
			var ad_items: Array = ad["items"] as Array
			if not ad_items.is_empty():
				header_title = "📦 صندوق الإمداد الجوي (AirDrop)"
				is_airdrop_near = true
				for it in ad_items:
					_nearby_loot_items.append(it as Dictionary)
				break

	# 2. Next priority: Enemy Death Crates within 3.6m!
	for dc in _death_crates:
		if not bool(dc["active"]): continue
		var dp: Vector3 = dc["pos"] as Vector3
		if p2.distance_to(Vector2(dp.x, dp.z)) < 3.6:
			var d_items: Array = dc["items"] as Array
			if not d_items.is_empty():
				if header_title == "":
					header_title = str(dc["title"])
				for it in d_items:
					_nearby_loot_items.append(it as Dictionary)

	# 3. Ground Loot Pickups within 3.4m!
	for l in _loots:
		if not bool(l["active"]): continue
		var lp: Vector3 = l["pos"] as Vector3
		if p2.distance_to(Vector2(lp.x, lp.z)) < 3.4:
			if header_title == "":
				header_title = "🎒 الغنائم القريبة (لوت الأرض)"
			_nearby_loot_items.append(l["item"] as Dictionary)

	_hud.update_proximity_loot(header_title, is_airdrop_near, _nearby_loot_items)

func _apply_loot_item(spec: Dictionary) -> void:
	var kind: String = str(spec.get("kind", "ammo"))
	if _sound != null:
		_sound.play_loot()
	match kind:
		"wpn_ak":
			_unlock_weapon_slot(0, 30, 60, "🔫 التقطت سلاح كلاش AK-47!")
		"wpn_shotgun":
			_unlock_weapon_slot(1, 8, 24, "🔫 التقطت شوتقن M870!")
		"wpn_sniper":
			_unlock_weapon_slot(2, 5, 15, "🎯 التقطت قناصة باريت .50!")
		"wpn_revolver":
			_unlock_weapon_slot(3, 6, 24, "🔫 التقطت مسدس ريفولفر .44!")
		"shield_lvl3":
			_shield = 100.0
			_hud.show_toast("🛡 ارتديت درع ليفل 3 أسطوري (100/100)!")
		"shield":
			_shield = minf(100.0, _shield + 50.0)
			_hud.show_toast("🛡 ارتديت درعاً تكتيكياً (+50)!")
		"medkit2":
			_medkits += 2
			_hud.show_toast("🏥 التقطت ×2 حقيبة إسعافات أولية!")
		"medkit":
			_medkits += 1
			_hud.show_toast("🏥 التقطت حقيبة إسعافات أولية!")
		"grenade":
			_grenades_left += 2
			_hud.show_toast("💣 التقطت ×2 قنبلة يدوية!")
		"ammo_sniper":
			for i in range(_weapons_runtime.size()):
				if str(_weapons_runtime[i]["id"]) == "sniper":
					_ammo_state[i]["res"] = int(_ammo_state[i]["res"]) + 15
			_sync_hud()
			_hud.show_toast("🎯 التقطت +15 ذخيرة قناصة باريت .50!")
		"ammo_rifle":
			for i in range(_weapons_runtime.size()):
				if str(_weapons_runtime[i]["id"]) == "assault" or str(_weapons_runtime[i]["id"]) == "smg":
					_ammo_state[i]["res"] = int(_ammo_state[i]["res"]) + 60
			_sync_hud()
			_hud.show_toast("🔫 التقطت +60 ذخيرة كلاش AK-47!")
		_:
			for i in range(_ammo_state.size()):
				_ammo_state[i]["res"] = int(_ammo_state[i]["res"]) + int(_weapons_runtime[i]["mag"])
			_sync_hud()
			_hud.show_toast("🔫 التقطت صندوق ذخيرة لجميع الأسلحة!")

func _unlock_weapon_slot(slot_idx: int, mag_add: int, res_add: int, toast_msg: String) -> void:
	if slot_idx < 0 or slot_idx >= _weapons_runtime.size():
		return
	var was_owned: bool = _owned_slots[slot_idx]
	_owned_slots[slot_idx] = true
	if not was_owned:
		_ammo_state[slot_idx]["mag"] = mag_add
		_ammo_state[slot_idx]["res"] = int(_ammo_state[slot_idx]["res"]) + res_add
	else:
		_ammo_state[slot_idx]["res"] = int(_ammo_state[slot_idx]["res"]) + mag_add + res_add
	_hud.update_slot_labels(_weapons_runtime, _owned_slots)
	if _active_slot < 0:
		_select_slot(slot_idx)
	else:
		_sync_hud()
	_hud.show_toast(toast_msg)

func _pickup_loot_by_uid(uid: String) -> void:
	if uid == "" or _match_over or not _player_alive:
		return
	# Check AirDrops
	for ad in _airdrops:
		if bool(ad["looted"]): continue
		var items: Array = ad["items"] as Array
		for idx in range(items.size()):
			var it: Dictionary = items[idx] as Dictionary
			if str(it.get("uid", "")) == uid:
				items.remove_at(idx)
				_apply_loot_item(it)
				if items.is_empty():
					ad["looted"] = true
					(ad["smoke"] as Node3D).visible = false
				return
	# Check Death Crates
	for dc in _death_crates:
		if not bool(dc["active"]): continue
		var items: Array = dc["items"] as Array
		for idx in range(items.size()):
			var it: Dictionary = items[idx] as Dictionary
			if str(it.get("uid", "")) == uid:
				items.remove_at(idx)
				_apply_loot_item(it)
				if items.is_empty():
					dc["active"] = false
					(dc["node"] as Node3D).visible = false
				return
	# Check Ground Loots
	for l in _loots:
		if not bool(l["active"]): continue
		var it: Dictionary = l["item"] as Dictionary
		if str(it.get("uid", "")) == uid:
			l["active"] = false
			(l["node"] as Node3D).visible = false
			_apply_loot_item(it)
			return

func _pickup_first_nearby_loot() -> void:
	if _nearby_loot_items.is_empty():
		return
	var first_uid: String = str(_nearby_loot_items[0].get("uid", ""))
	_pickup_loot_by_uid(first_uid)

func _pickup_all_nearby_loot() -> void:
	if _nearby_loot_items.is_empty():
		return
	var uids: Array[String] = []
	for it in _nearby_loot_items:
		uids.append(str(it.get("uid", "")))
	for u in uids:
		_pickup_loot_by_uid(u)

func _update_sandstorm_zone(delta: float) -> void:
	var ph: Dictionary = ZONE_PHASES[mini(_phase_idx, ZONE_PHASES.size() - 1)]
	_phase_timer -= delta
	if _phase_shrinking:
		var dur: float = maxf(1.0, float(ph["shrink"]))
		var frac: float = clampf(1.0 - (_phase_timer / dur), 0.0, 1.0)
		_zone_radius = lerpf(_shrink_start_r, _next_zone_radius, frac)
		_zone_center = _shrink_start_c.lerp(_next_zone_center, frac)
		_sync_storm_wall()
		if _phase_timer <= 0.0:
			_phase_shrinking = false
			_phase_idx = mini(_phase_idx + 1, ZONE_PHASES.size() - 1)
			var nph: Dictionary = ZONE_PHASES[_phase_idx]
			_phase_timer = float(nph["wait"])
			_next_zone_radius = float(nph["radius"])
			_next_zone_center = _zone_center + Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0))
	else:
		if _phase_timer <= 0.0:
			_phase_shrinking = true
			_shrink_start_r = _zone_radius; _shrink_start_c = _zone_center
			_phase_timer = float(ph["shrink"])
			_hud.show_toast("⚠ عاصفة الهبوب بدأت بالانغلاق — تحرك للمنطقة الآمنة!")

	_storm_tick_t += delta
	if _storm_tick_t >= 1.0:
		_storm_tick_t = 0.0
		var dps: float = float(ph["dps"])
		if _phase == PlayerPhase.ON_FOOT or _phase == PlayerPhase.IN_VEHICLE:
			var p2 := Vector2(_player_root.position.x, _player_root.position.z)
			if p2.distance_to(_zone_center) > _zone_radius:
				_damage_player(dps, "عاصفة الهبوب")
		for b in _bots:
			if not bool(b["alive"]): continue
			var bn: Node3D = b["node"] as Node3D
			if Vector2(bn.position.x, bn.position.z).distance_to(_zone_center) > _zone_radius:
				b["hp"] = int(b["hp"]) - int(ceil(dps))
				if int(b["hp"]) <= 0:
					_eliminate_bot(b, "عاصفة الهبوب", false, false)

func _update_bots(delta: float) -> void:
	var p_pos: Vector3 = _player_root.position
	var player_targetable: bool = (_player_alive and (_phase == PlayerPhase.ON_FOOT or _phase == PlayerPhase.IN_VEHICLE))
	var allow_bot_pvp: bool = (player_targetable and _landed_elapsed_t >= 18.0)

	for bi in range(_bots.size()):
		var b: Dictionary = _bots[bi]
		if not bool(b["alive"]): continue
		var bn: Node3D = b["node"] as Node3D
		var bchar: CombatCharacter = b["char"] as CombatCharacter

		if float(b["spotted_t"]) > 0.0:
			b["spotted_t"] = float(b["spotted_t"]) - delta

		var target_pos: Vector3 = Vector3.ZERO
		var target_is_player: bool = false
		var target_bot_idx: int = -1
		var best_dist: float = 70.0

		var dist_p: float = bn.position.distance_to(p_pos)
		if player_targetable and dist_p < best_dist:
			if not _ray_hits_obstacle(bn.position + Vector3(0, 1.4, 0), p_pos + Vector3(0, 1.3, 0)):
				best_dist = dist_p; target_pos = p_pos; target_is_player = true

		if allow_bot_pvp:
			for oi in range(_bots.size()):
				if oi == bi or not bool(_bots[oi]["alive"]): continue
				var opos: Vector3 = (_bots[oi]["node"] as Node3D).position
				var od: float = bn.position.distance_to(opos)
				if od < minf(best_dist, 40.0):
					if not _ray_hits_obstacle(bn.position + Vector3(0, 1.4, 0), opos + Vector3(0, 1.3, 0)):
						best_dist = od; target_pos = opos; target_is_player = false; target_bot_idx = oi

		var b2 := Vector2(bn.position.x, bn.position.z)
		var move_dir := Vector2.ZERO
		var sprinting: bool = false
		if b2.distance_to(_zone_center) > _zone_radius * 0.85:
			move_dir = (_zone_center - b2).normalized()
			sprinting = true
		elif best_dist < 70.0:
			var to_t := Vector2(target_pos.x - bn.position.x, target_pos.z - bn.position.z).normalized()
			if best_dist > 26.0:
				move_dir = to_t; sprinting = true
			else:
				move_dir = Vector2(-to_t.y, to_t.x) * (1.0 if (bi % 2 == 0) else -1.0)
		else:
			b["wander_t"] = float(b["wander_t"]) - delta
			if float(b["wander_t"]) <= 0.0:
				b["wander_t"] = randf_range(3.0, 6.0)
				b["wander_dir"] = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			move_dir = b["wander_dir"] as Vector2

		var b_spd: float = 5.4 if sprinting else 3.4
		var b_next: Vector3 = bn.position + Vector3(move_dir.x, 0.0, move_dir.y) * b_spd * delta
		b_next.x = clampf(b_next.x, -380.0, 380.0); b_next.z = clampf(b_next.z, -380.0, 380.0)
		b_next = _resolve_world_collision(b_next, 0.44)
		b_next.y = _terrain_height(b_next.x, b_next.z)
		bn.position = b_next

		# Remy faces +Z in Mixamo, so orient bot towards target or movement (+PI)!
		if best_dist < 70.0:
			var d_t := Vector2(target_pos.x - bn.position.x, target_pos.z - bn.position.z)
			bn.rotation.y = atan2(d_t.x, d_t.y)
		elif move_dir.length() > 0.1:
			bn.rotation.y = atan2(move_dir.x, move_dir.y)

		b["fire_cd"] = float(b["fire_cd"]) - delta
		if best_dist < 62.0 and float(b["fire_cd"]) <= 0.0:
			b["fire_cd"] = randf_range(0.95, 1.85)
			b["spotted_t"] = 3.5
			bchar.play_state("fire", true)
			var from_p: Vector3 = bchar.get_muzzle_global_pos()
			var aim_p: Vector3 = target_pos + Vector3(randf_range(-0.7, 0.7), randf_range(0.8, 1.5), randf_range(-0.7, 0.7))
			_spawn_tracer(from_p, aim_p, Color(1.0, 0.56, 0.20))
			if _sound != null: _sound.play_distant_shot(dist_p)

			if target_is_player:
				var hit_chance: float = 0.20 if _phase == PlayerPhase.IN_VEHICLE else 0.32
				if randf() < hit_chance:
					_damage_player(randf_range(6.0, 12.0), str(b["name"]))
			elif target_bot_idx != -1:
				b["fire_cd"] = randf_range(1.7, 3.0)
				if randf() < 0.25:
					var victim: Dictionary = _bots[target_bot_idx]
					victim["hp"] = int(victim["hp"]) - randi_range(8, 15)
					if int(victim["hp"]) > 0 and int(victim["hp"]) <= 35 and int(victim.get("heals_left", 0)) > 0:
						victim["heals_left"] = int(victim["heals_left"]) - 1
						victim["hp"] = mini(100, int(victim["hp"]) + 45)
					elif int(victim["hp"]) <= 0:
						_eliminate_bot(victim, str(b["name"]), false, false)
		elif move_dir.length() > 0.1:
			bchar.play_state("run" if sprinting else "walk")
		else:
			bchar.play_state("idle")

func _fire_weapon() -> void:
	if _active_slot < 0:
		_fire_held = false
		_hud.show_toast("⚠ ليس لديك سلاح! ابحث عن الأسلحة في البيوت أو الصناديق القريبة")
		return
	var w: Dictionary = _weapons_runtime[_active_slot]
	var st: Dictionary = _ammo_state[_active_slot]
	if int(st["mag"]) <= 0:
		_start_reload(); return
	st["mag"] = int(st["mag"]) - 1
	_fire_cd = 1.0 / float(w["rpm"])
	_recoil_pitch += float(w["recoil"]) * (0.72 if _is_crouched else 1.0)
	_character.play_state("fire", true)
	if _sound != null: _sound.play_gunshot(str(w.get("id", "assault")))
	_sync_hud()

	var cam_origin: Vector3 = _camera.global_position
	var cam_fwd: Vector3 = -_camera.global_transform.basis.z
	var muz: Vector3 = _character.get_muzzle_global_pos()
	_muzzle_light.global_position = muz; _flash_t = 0.05

	var pellets: int = int(w["pellets"])
	var spread: float = float(w["spread"]) * (0.30 if _is_ads else (0.70 if _is_crouched else 1.0))
	var max_r: float = float(w["range"])
	var base_dmg: int = int(w["dmg"])

	for _p in range(pellets):
		var dir: Vector3 = (cam_fwd + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), 0.0)).normalized()
		var wall_t: float = _ray_obstacles_dist(cam_origin, dir, max_r)
		var best_t: float = wall_t
		var hit_pos: Vector3 = cam_origin + dir * wall_t
		var hit_bot: Dictionary = {}
		var is_head: bool = false

		for b in _bots:
			if not bool(b["alive"]): continue
			var bpos: Vector3 = (b["node"] as Node3D).global_position
			var h_dist: float = _ray_sphere(cam_origin, dir, bpos + Vector3(0.0, 1.62, 0.0), 0.28)
			if h_dist > 0.0 and h_dist < best_t:
				best_t = h_dist; hit_bot = b; is_head = true; hit_pos = cam_origin + dir * h_dist
			var b_dist: float = _ray_sphere(cam_origin, dir, bpos + Vector3(0.0, 0.94, 0.0), 0.46)
			if b_dist > 0.0 and b_dist < best_t:
				best_t = b_dist; hit_bot = b; is_head = false; hit_pos = cam_origin + dir * b_dist

		var hit_remote_id: int = -1
		for rpid in _remote_players.keys():
			var rp: Dictionary = _remote_players[rpid] as Dictionary
			if not bool(rp["alive"]): continue
			var rpos: Vector3 = (rp["node"] as Node3D).global_position
			var rh_d: float = _ray_sphere(cam_origin, dir, rpos + Vector3(0.0, 1.62, 0.0), 0.30)
			if rh_d > 0.0 and rh_d < best_t:
				best_t = rh_d; hit_bot = {}; hit_remote_id = int(rpid); is_head = true; hit_pos = cam_origin + dir * rh_d
			var rb_d: float = _ray_sphere(cam_origin, dir, rpos + Vector3(0.0, 0.94, 0.0), 0.48)
			if rb_d > 0.0 and rb_d < best_t:
				best_t = rb_d; hit_bot = {}; hit_remote_id = int(rpid); is_head = false; hit_pos = cam_origin + dir * rb_d

		_spawn_tracer(muz, hit_pos, Color(1.0, 0.88, 0.36))
		if _online != null and _online.is_online_active:
			_online.broadcast_weapon_fire(muz, hit_pos, _active_slot)

		if hit_remote_id != -1:
			var rp: Dictionary = _remote_players[hit_remote_id] as Dictionary
			var final_dmg: int = int(round(float(base_dmg) * (2.5 if is_head else 1.0)))
			if _sound != null: _sound.play_hit(is_head)
			var scr: Vector2 = _camera.unproject_position(hit_pos)
			_hud.show_hit(scr, final_dmg, is_head, false, str(rp["name"]))
			if _online != null:
				_online.send_player_hit(hit_remote_id, final_dmg, is_head, _my_nickname)
		elif not hit_bot.is_empty():
			hit_bot["spotted_t"] = 4.5
			var final_dmg: int = int(round(float(base_dmg) * (2.5 if is_head else 1.0)))
			hit_bot["hp"] = int(hit_bot["hp"]) - final_dmg
			var killed: bool = int(hit_bot["hp"]) <= 0
			if _sound != null: _sound.play_hit(is_head)
			var scr: Vector2 = _camera.unproject_position(hit_pos)
			_hud.show_hit(scr, final_dmg, is_head, killed, str(hit_bot["name"]))
			if killed:
				_eliminate_bot(hit_bot, _my_nickname, true, is_head)

func _eliminate_bot(bot: Dictionary, killer: String, by_player: bool, is_head: bool) -> void:
	if not bool(bot["alive"]): return
	bot["alive"] = false
	var bname: String = str(bot["name"])
	var bpos: Vector3 = (bot["node"] as Node3D).position
	var bchar: CombatCharacter = bot["char"] as CombatCharacter
	bchar.set_weapon_stowed(true)
	bchar.play_state("die", true)

	_spawn_death_crate(bpos + Vector3(0.6, 0.0, 0.0), bname)

	if by_player:
		_kills += 1
		if is_head: _headshots += 1
		_hud.push_killfeed("🔥 أنت [%s] ➔ %s" % ["رأس!" if is_head else "قتل", bname])
	else:
		_hud.push_killfeed("💀 %s قضى على %s" % [killer, bname])
	_check_victory()

func _damage_player(amount: float, attacker: String) -> void:
	if not _player_alive or _match_over: return
	_hud.flash_player_hurt()
	if _shield > 0.0:
		var abs_sh: float = minf(_shield, amount * 0.65)
		_shield -= abs_sh; amount -= abs_sh
	_hp = maxf(0.0, _hp - amount)
	if _hp <= 0.0:
		_player_alive = false
		if _phase == PlayerPhase.IN_VEHICLE:
			_exit_vehicle()
		_character.play_state("die", true)
		_hud.push_killfeed("💀 تم إقصاؤك بواسطة %s" % attacker)
		if _online != null and _online.is_online_active:
			_online.broadcast_elimination(_online.get_my_peer_id(), attacker, _my_nickname, false)
		_finish_match(false)

func _check_victory() -> void:
	if _match_over or not _player_alive: return
	var alive_enemies: int = 0
	for b in _bots:
		if bool(b["alive"]): alive_enemies += 1
	for rpid in _remote_players.keys():
		if bool((_remote_players[rpid] as Dictionary)["alive"]): alive_enemies += 1
	if alive_enemies == 0:
		_finish_match(true)

func _finish_match(victory: bool) -> void:
	_match_over = true; _fire_held = false; _is_ads = false
	_hud.set_aim_state(false, false); _hud.set_prompt(""); _hud.set_telemetry("")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var alive_bots: int = 0
	for b in _bots:
		if bool(b["alive"]): alive_bots += 1
	var rank: int = 1 if victory else (alive_bots + 1)
	var gold: int = (450 if victory else maxi(50, (22 - rank) * 14)) + _kills * 50 + _headshots * 30
	var xp: int = (320 if victory else maxi(40, (22 - rank) * 10)) + _kills * 40
	_rewards_earned = {"gold": gold, "xp": xp, "victory": victory, "kills": _kills}
	if victory and _sound != null: _sound.play_booyah()
	if _sound != null:
		_sound.update_vehicle_engine(false, 0.0, false)
		_sound.update_plane_audio(false, 0.0)
	_hud.show_match_result(victory, rank, 21 + _remote_players.size(), _kills, _headshots, gold, xp)

func _update_hud_frame() -> void:
	var alive_count: int = 1 if _player_alive else 0
	var p2 := Vector2(_player_root.position.x, _player_root.position.z)
	var bot_blips: Array[Vector2] = []
	for b in _bots:
		if bool(b["alive"]):
			alive_count += 1
			var bp := Vector2((b["node"] as Node3D).position.x, (b["node"] as Node3D).position.z)
			if float(b["spotted_t"]) > 0.0 or bp.distance_to(p2) < 62.0:
				bot_blips.append(bp)
	for rpid in _remote_players.keys():
		var rp: Dictionary = _remote_players[rpid] as Dictionary
		if bool(rp["alive"]):
			alive_count += 1
			var rn: Node3D = rp["node"] as Node3D
			bot_blips.append(Vector2(rn.position.x, rn.position.z))

	var veh_blips: Array[Vector2] = []
	for v in _vehicles:
		var vn: Node3D = v["node"] as Node3D
		veh_blips.append(Vector2(vn.position.x, vn.position.z))

	var loot_blips: Array[Vector2] = []
	for l in _loots:
		if bool(l["active"]):
			var lp: Vector3 = l["pos"] as Vector3
			var l2 := Vector2(lp.x, lp.z)
			if l2.distance_to(p2) < 75.0:
				loot_blips.append(l2)

	var drop_blips: Array[Vector2] = []
	for ad in _airdrops:
		if not bool(ad["looted"]):
			var an: Node3D = ad["node"] as Node3D
			drop_blips.append(Vector2(an.position.x, an.position.z))

	var sec: int = maxi(0, int(ceil(_phase_timer)))
	var z_txt: String = ("⚠ العاصفة تنغلق! • 00:%02d" % sec) if _phase_shrinking else ("🌪 عاصفة الهبوب (مرحلة %d) • 00:%02d" % [_phase_idx + 1, sec])
	var in_storm: bool = (_phase == PlayerPhase.ON_FOOT or _phase == PlayerPhase.IN_VEHICLE) and (p2.distance_to(_zone_center) > _zone_radius)

	_hud.update_vitals(_hp, _shield, _medkits, _grenades_left, _healing_t)
	_hud.update_match_counters(alive_count, _kills, z_txt, _get_landmark_name(p2), in_storm)
	_hud.update_maps(
		p2, _yaw, _zone_center, _zone_radius, _next_zone_center, _next_zone_radius,
		Vector2(_plane_start.x, _plane_start.z), Vector2(_plane_end.x, _plane_end.z),
		Vector2(_plane_node.position.x, _plane_node.position.z), _plane_active,
		bot_blips, veh_blips, loot_blips, drop_blips
	)

func _get_landmark_name(p2: Vector2) -> String:
	if _phase == PlayerPhase.IN_PLANE: return "طائرة الإنزال الجوي"
	if p2.distance_to(Vector2(0, -145)) < 55.0: return "الفاشر — المدينة"
	if p2.distance_to(Vector2(185, 0)) < 58.0: return "المطار العسكري"
	if p2.distance_to(Vector2(-180, 0)) < 58.0: return "واحة التبلدي"
	if p2.distance_to(Vector2(0, 0)) < 48.0: return "محطة الوقود والطريق السريع"
	if p2.distance_to(Vector2(0, 175)) < 58.0: return "جبل مرة الصخري"
	return "سهول غرب السودان"

# ==================== 9. COLLISION & GEOMETRY HELPERS ====================
func _resolve_world_collision(pos: Vector3, radius: float) -> Vector3:
	var out: Vector3 = pos
	for box in _obstacles:
		if out.y >= box.end.y: continue
		var cx: float = clampf(out.x, box.position.x, box.end.x)
		var cz: float = clampf(out.z, box.position.z, box.end.z)
		var dx: float = out.x - cx; var dz: float = out.z - cz
		var d2: float = dx * dx + dz * dz
		if d2 < radius * radius:
			var dist: float = sqrt(d2)
			if dist > 0.0001:
				var push: float = radius - dist
				out.x += (dx / dist) * push; out.z += (dz / dist) * push
			else:
				out.z += radius
	return out

func _ray_hits_obstacle(a: Vector3, b: Vector3) -> bool:
	var diff: Vector3 = b - a
	var dist: float = diff.length()
	if dist < 0.05: return false
	return _ray_obstacles_dist(a, diff / dist, dist) < dist - 0.1

func _ray_obstacles_dist(ro: Vector3, rd: Vector3, max_d: float) -> float:
	var best: float = max_d
	for box in _obstacles:
		var hit_v: Variant = box.intersects_ray(ro, rd)
		if hit_v != null:
			var d: float = ro.distance_to(hit_v as Vector3)
			if d > 0.05 and d < best: best = d
	return best

func _ray_sphere(ro: Vector3, rd: Vector3, center: Vector3, rad: float) -> float:
	var oc: Vector3 = ro - center
	var b: float = oc.dot(rd)
	var c: float = oc.dot(oc) - rad * rad
	var disc: float = b * b - c
	if disc < 0.0: return -1.0
	var t: float = -b - sqrt(disc)
	return t if t > 0.0 else -1.0

func _spawn_tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var dist: float = a.distance_to(b)
	if dist < 0.2: return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.015; cm.bottom_radius = 0.015; cm.height = dist
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 3.0
	mi.material_override = mat
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_tracers.append({"node": mi, "t": 0.06})

func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		var tr: Dictionary = _tracers[i]
		tr["t"] = float(tr["t"]) - delta
		if float(tr["t"]) <= 0.0:
			var n: Node3D = tr["node"] as Node3D
			if is_instance_valid(n): n.queue_free()
			_tracers.remove_at(i)

func _find_files_in(folder: String, exts: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(folder)
	if d == null: return out
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not fn.begins_with(".") and not d.current_is_dir() and not fn.ends_with(".import"):
			if exts.has(fn.get_extension().to_lower()):
				out.append(folder.path_join(fn))
		fn = d.get_next()
	d.list_dir_end()
	out.sort()
	return out

func _get_node_aabb(node: Node, parent_xf: Transform3D) -> AABB:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	var res := AABB(); var has_any := false
	if node is VisualInstance3D:
		var lb: AABB = (node as VisualInstance3D).get_aabb()
		if lb.size != Vector3.ZERO:
			res = cur_xf * lb; has_any = true
	for c in node.get_children():
		var cb: AABB = _get_node_aabb(c, cur_xf)
		if cb.size != Vector3.ZERO:
			res = cb if not has_any else res.merge(cb)
			has_any = true
	return res

# ==================== 10. CONTINUOUS AMBIENT & PLANE AUDIO ====================
func _update_ambient_audio(_delta: float) -> void:
	if _sound == null:
		return
	var pdist: float = _player_root.position.distance_to(_plane_node.position) if _plane_node != null else 999.0
	_sound.update_plane_audio(_plane_active, 0.0 if _phase == PlayerPhase.IN_PLANE else pdist)
	match _phase:
		PlayerPhase.IN_PLANE:
			_sound.update_wind_audio("plane")
			_sound.update_vehicle_engine(false, 0.0, false)
		PlayerPhase.SKYDIVING:
			_sound.update_wind_audio("skydive")
			_sound.update_vehicle_engine(false, 0.0, false)
		PlayerPhase.PARACHUTING:
			_sound.update_wind_audio("parachute")
			_sound.update_vehicle_engine(false, 0.0, false)
		PlayerPhase.IN_VEHICLE:
			_sound.update_wind_audio("vehicle")
		_:
			_sound.update_wind_audio("ground")
			_sound.update_vehicle_engine(false, 0.0, false)

# ==================== 11. REAL-TIME ONLINE MULTIPLAYER SYNC ====================
func _setup_online_multiplayer() -> void:
	if _online == null or not _online.is_online_active:
		return
	var my_id: int = _online.get_my_peer_id()
	for pid in _online.players.keys():
		var ipid: int = int(pid)
		if ipid == my_id:
			continue
		var pinfo: Dictionary = _online.players[pid] as Dictionary
		_spawn_remote_player(ipid, str(pinfo.get("name", "لاعب_%d" % ipid)))

	_online.remote_player_state.connect(_on_remote_state)
	_online.remote_player_fired.connect(_on_remote_fire)
	_online.remote_player_hit.connect(_on_remote_hit)
	_online.remote_player_eliminated.connect(_on_remote_eliminated)

func _spawn_remote_player(pid: int, pname: String) -> void:
	if _remote_players.has(pid):
		return
	var root := Node3D.new()
	root.position = _plane_start
	add_child(root)

	var rc := CombatCharacter.new()
	root.add_child(rc)
	rc.setup_as_bot(Color(0.18, 0.42, 0.85), Color(0.12, 0.20, 0.36))
	rc.equip_slot(0)

	var tag := Label3D.new()
	tag.text = "🌐 " + pname
	tag.position = Vector3(0.0, 2.18, 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 44
	tag.pixel_size = 0.0065
	tag.modulate = Color(1.0, 0.88, 0.32)
	tag.outline_size = 8
	tag.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	root.add_child(tag)

	_remote_players[pid] = {
		"node": root,
		"char": rc,
		"name": pname,
		"alive": true,
		"target_pos": root.position,
		"target_yaw": 0.0,
		"slot": 0
	}

func _update_remote_players(delta: float) -> void:
	if _online == null or not _online.is_online_active:
		return
	for rpid in _remote_players.keys():
		var rp: Dictionary = _remote_players[rpid] as Dictionary
		var rn: Node3D = rp["node"] as Node3D
		rn.position = rn.position.lerp(rp["target_pos"] as Vector3, minf(1.0, delta * 14.0))
		rn.rotation.y = lerp_angle(rn.rotation.y, float(rp["target_yaw"]), minf(1.0, delta * 14.0))

	_net_sync_cd -= delta
	if _net_sync_cd <= 0.0:
		_net_sync_cd = 0.05
		var anim_st: String = "idle"
		if _phase == PlayerPhase.SKYDIVING: anim_st = "fall"
		elif _phase == PlayerPhase.PARACHUTING: anim_st = "parachute"
		elif _phase == PlayerPhase.IN_VEHICLE: anim_st = "sit"
		elif _is_sprinting: anim_st = "run"
		elif _is_crouched: anim_st = "crouch"
		_online.broadcast_player_state({
			"p": _player_root.position,
			"y": _player_root.rotation.y,
			"ph": int(_phase),
			"st": anim_st,
			"sl": _active_slot,
			"al": _player_alive
		})

func _on_remote_state(pid: int, state: Dictionary) -> void:
	if not _remote_players.has(pid):
		var pinfo: Dictionary = _online.players.get(pid, {}) as Dictionary
		_spawn_remote_player(pid, str(pinfo.get("name", "لاعب_%d" % pid)))
	var rp: Dictionary = _remote_players[pid] as Dictionary
	rp["target_pos"] = state.get("p", Vector3.ZERO)
	rp["target_yaw"] = float(state.get("y", 0.0))
	rp["alive"] = bool(state.get("al", true))
	var rc: CombatCharacter = rp["char"] as CombatCharacter
	var rph: int = int(state.get("ph", 0))
	rc.visible = (rph != int(PlayerPhase.IN_PLANE))
	var sl: int = int(state.get("sl", 0))
	if sl != int(rp["slot"]):
		rp["slot"] = sl
		rc.equip_slot(sl)
	rc.play_state(str(state.get("st", "idle")))

func _on_remote_fire(pid: int, origin: Vector3, hit_pos: Vector3, _slot_idx: int) -> void:
	_spawn_tracer(origin, hit_pos, Color(0.45, 0.90, 1.0))
	if _sound != null:
		_sound.play_distant_shot(_player_root.position.distance_to(origin))
	if _remote_players.has(pid):
		var rp: Dictionary = _remote_players[pid] as Dictionary
		(rp["char"] as CombatCharacter).play_state("fire", true)

func _on_remote_hit(target_peer_id: int, dmg: int, is_head: bool, attacker_name: String) -> void:
	if _online == null or target_peer_id != _online.get_my_peer_id():
		return
	if _sound != null:
		_sound.play_hit(is_head)
	_damage_player(float(dmg), attacker_name)

func _on_remote_eliminated(victim_peer_id: int, killer_name: String, victim_name: String, is_head: bool) -> void:
	if _remote_players.has(victim_peer_id):
		var rp: Dictionary = _remote_players[victim_peer_id] as Dictionary
		rp["alive"] = false
		(rp["char"] as CombatCharacter).play_state("die", true)
	if killer_name == _my_nickname:
		_kills += 1
		if is_head: _headshots += 1
	_hud.push_killfeed("🌐 %s قضى على %s" % [killer_name, victim_name])
	_check_victory()
