extends Node3D
class_name Lobby3DStage

# ==================== HABOB PRO — SUNLIT DESERT FORWARD BASE LOBBY ====================
# - Bright warm Golden-Hour Sudanese desert sky (eliminates the dark black void!)
# - Balanced Filmic lighting (eliminates blinding white overexposure on Remy!)
# - Textured desert terrain + tactical concrete helipad + sandbags, crates & radar mast
# - Login camera frames Remy cleanly on the LEFT-CENTER (never hidden behind the login card!)

var camera: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _turntable: Node3D
var _hero: CombatCharacter
var _music_player: AudioStreamPlayer

var _target_yaw: float = 0.22
var _current_yaw: float = 0.22
var _is_login_view: bool = true
var _dragging: bool = false
var _last_drag_x: float = 0.0

var loaded_character_name: String = "المجسم الافتراضي"
var loaded_sky_name: String = "شمس صحراء السودان الذهبية"
var loaded_music_name: String = "بدون موسيقى"
var available_animations: Array[String] = []

func _ready() -> void:
	_setup_sunlit_environment()
	_build_desert_tactical_base()
	_spawn_armed_hero_and_music()

func _setup_sunlit_environment() -> void:
	# 1. Warm Golden-Hour Sun (balanced energy = 1.12 so clothes NEVER bleach white!)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-28.0, -38.0, 0.0)
	_sun.light_color = Color(1.0, 0.92, 0.80)
	_sun.light_energy = 1.12
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 32.0
	add_child(_sun)

	# 2. Subtle Warm-Sky Back Rim Light (carves edge cleanly without blinding glow!)
	var rim_light := SpotLight3D.new()
	rim_light.position = Vector3(-2.1, 2.5, -2.6)
	rim_light.light_color = Color(1.0, 0.86, 0.68)
	rim_light.light_energy = 1.15
	rim_light.spot_range = 9.0
	rim_light.spot_angle = 45.0
	add_child(rim_light)
	rim_light.look_at(Vector3(0.0, 1.1, 0.0), Vector3.UP)

	# 3. Crisp Golden-Hour Desert Sky (bright horizon, warm desert bounce, zero pitch-black void!)
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.18, 0.42, 0.72)
	smat.sky_horizon_color = Color(0.95, 0.72, 0.48)
	smat.sky_curve = 0.18
	smat.ground_horizon_color = Color(0.84, 0.64, 0.44)
	smat.ground_bottom_color = Color(0.55, 0.38, 0.24)
	smat.sun_angle_max = 18.0
	smat.sun_curve = 0.12
	sky.sky_material = smat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.58
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.94
	_env.glow_enabled = false
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.0085
	_env.fog_light_color = Color(0.90, 0.72, 0.52)

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.1
	camera.far = 220.0
	# Start framed for Login (Remy cleanly visible on LEFT-CENTER, clear of the right login panel!)
	camera.position = Vector3(0.55, 1.28, 3.85)
	add_child(camera)
	camera.look_at(Vector3(0.48, 0.96, 0.0), Vector3.UP)
	camera.make_current()

func _build_desert_tactical_base() -> void:
	# 1. Sunlit Sudanese Red-Gold Desert Terrain (extends far to horizon — ZERO black screen below!)
	var mat_sand := StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.90, 0.76, 0.60)
	mat_sand.roughness = 0.94
	if ResourceLoader.exists("res://textures/sand_red.png"):
		mat_sand.albedo_texture = load("res://textures/sand_red.png") as Texture2D
		mat_sand.uv1_scale = Vector3(36.0, 36.0, 1.0)
	if ResourceLoader.exists("res://textures/sand_red_n.png"):
		mat_sand.normal_enabled = true
		mat_sand.normal_texture = load("res://textures/sand_red_n.png") as Texture2D
		mat_sand.normal_scale = 0.6

	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new(); gm.size = Vector2(220.0, 220.0)
	ground.mesh = gm; ground.material_override = mat_sand
	add_child(ground)

	# 2. Tactical Concrete Military Helipad / Outpost Staging Pad
	var mat_conc := StandardMaterial3D.new()
	mat_conc.albedo_color = Color(0.38, 0.36, 0.34)
	mat_conc.roughness = 0.85

	var mat_pad_trim := StandardMaterial3D.new()
	mat_pad_trim.albedo_color = Color(0.84, 0.62, 0.18)
	mat_pad_trim.roughness = 0.65

	var outer_slab := MeshInstance3D.new()
	var osm := CylinderMesh.new(); osm.top_radius = 2.6; osm.bottom_radius = 2.8; osm.height = 0.06; osm.radial_segments = 16
	outer_slab.mesh = osm; outer_slab.material_override = mat_conc
	outer_slab.position = Vector3(0.0, 0.03, 0.0)
	add_child(outer_slab)

	# Subtle painted yellow helipad ring (non-blinding matte paint!)
	var paint_ring := MeshInstance3D.new()
	var prm := TorusMesh.new(); prm.inner_radius = 2.18; prm.outer_radius = 2.26; prm.rings = 48; prm.ring_segments = 8
	paint_ring.mesh = prm; paint_ring.material_override = mat_pad_trim
	paint_ring.position = Vector3(0.0, 0.058, 0.0)
	paint_ring.scale = Vector3(1.0, 0.25, 1.0)
	add_child(paint_ring)

	# 3. Turntable for Remy (clean low-profile tactical stand)
	_turntable = Node3D.new()
	add_child(_turntable)

	var mat_inner := StandardMaterial3D.new()
	mat_inner.albedo_color = Color(0.28, 0.27, 0.26)
	mat_inner.roughness = 0.78
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new(); dm.top_radius = 1.05; dm.bottom_radius = 1.18; dm.height = 0.08; dm.radial_segments = 12
	dais.mesh = dm; dais.material_override = mat_inner
	dais.position = Vector3(0.0, 0.08, 0.0)
	_turntable.add_child(dais)

	# 4. Background Military Outpost Props (Crates, Concrete Barriers, Sandbags, Desert Rocks & Comms Tower)
	var mat_crate := StandardMaterial3D.new()
	mat_crate.albedo_color = Color(0.28, 0.34, 0.22)
	mat_crate.roughness = 0.82

	var mat_sandbag := StandardMaterial3D.new()
	mat_sandbag.albedo_color = Color(0.68, 0.56, 0.40)
	mat_sandbag.roughness = 0.94

	var mat_rock := StandardMaterial3D.new()
	mat_rock.albedo_color = Color(0.56, 0.40, 0.28)
	mat_rock.roughness = 0.92
	if ResourceLoader.exists("res://textures/rock_desert.png"):
		mat_rock.albedo_texture = load("res://textures/rock_desert.png") as Texture2D

	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.24, 0.25, 0.26)
	mat_steel.metallic = 0.5; mat_steel.roughness = 0.55

	# Left Tactical Supply Crates + Concrete Barrier
	_add_box(Vector3(1.1, 0.75, 0.85), Vector3(-3.3, 0.375, -3.4), Vector3(0, 22, 0), mat_crate)
	_add_box(Vector3(0.75, 0.55, 0.65), Vector3(-3.1, 1.02, -3.3), Vector3(0, 8, 0), mat_crate)
	_add_box(Vector3(2.8, 1.15, 0.42), Vector3(-4.2, 0.575, -5.2), Vector3(0, 18, 0), mat_conc)

	# Right Sandbag Emplacement + Barrel + Crate
	for bi in range(4):
		_add_box(Vector3(0.72, 0.26, 0.38), Vector3(2.9 + float(bi) * 0.62, 0.13, -3.6), Vector3(0, -16, 0), mat_sandbag)
	for bi in range(3):
		_add_box(Vector3(0.70, 0.24, 0.36), Vector3(3.2 + float(bi) * 0.62, 0.37, -3.6), Vector3(0, -14, 0), mat_sandbag)
	_add_box(Vector3(0.95, 0.68, 0.75), Vector3(3.6, 0.34, -4.6), Vector3(0, -28, 0), mat_crate)

	# Background Radio / Watch Mast Silhouette (gives authentic Battle Royale camp depth!)
	_add_box(Vector3(0.18, 9.5, 0.18), Vector3(-6.2, 4.75, -13.5), Vector3.ZERO, mat_steel)
	_add_box(Vector3(2.4, 0.12, 0.12), Vector3(-6.2, 8.6, -13.5), Vector3.ZERO, mat_steel)
	_add_box(Vector3(1.6, 0.10, 0.10), Vector3(-6.2, 7.2, -13.5), Vector3.ZERO, mat_steel)

	# Distant Sunlit Desert Dunes & Rocky Hills along the Horizon (zero empty horizon!)
	var hills: Array[Array] = [
		[Vector3(-18.0, 1.2, -26.0), Vector3(14.0, 3.6, 8.0)],
		[Vector3(2.0,   1.6, -34.0), Vector3(20.0, 4.8, 10.0)],
		[Vector3(22.0,  1.4, -24.0), Vector3(15.0, 4.0, 9.0)],
		[Vector3(-32.0, 2.2, -38.0), Vector3(22.0, 6.2, 12.0)],
		[Vector3(36.0,  2.0, -36.0), Vector3(22.0, 5.8, 12.0)]
	]
	for h in hills:
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 1.6; sm.radial_segments = 14; sm.rings = 8
		rock.mesh = sm; rock.material_override = mat_rock
		rock.position = h[0] as Vector3
		rock.scale = h[1] as Vector3
		add_child(rock)

func _add_box(sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	add_child(mi)

func _spawn_armed_hero_and_music() -> void:
	_hero = CombatCharacter.new()
	_hero.position = Vector3(0.0, 0.12, 0.0)
	_turntable.add_child(_hero)
	_hero.setup_character()
	loaded_character_name = _hero.loaded_character_name
	available_animations = _hero.available_animations

	var music_files: Array[String] = _find_files_recursive("res://assets_drop", ["mp3", "ogg", "wav"], ["sfx"])
	if not music_files.is_empty():
		var stream: Resource = load(music_files[0])
		if stream is AudioStream:
			_music_player = AudioStreamPlayer.new()
			_music_player.stream = stream as AudioStream
			_music_player.volume_db = -6.0
			_music_player.finished.connect(func(): _music_player.play())
			add_child(_music_player)
			_music_player.play()
			loaded_music_name = music_files[0].get_file()

func cycle_next_animation() -> String:
	if _hero == null: return ""
	return _hero.cycle_next_animation()

func cycle_next_weapon() -> String:
	if _hero == null: return ""
	return _hero.cycle_next_weapon()

func get_current_weapon_name() -> String:
	if _hero == null: return ""
	return str(_hero.get_current_weapon_info().get("name", ""))

func set_login_camera_mode(login_mode: bool) -> void:
	_is_login_view = login_mode

func set_music_volume_linear(vol: float) -> void:
	if _music_player != null:
		if vol <= 0.01:
			_music_player.volume_db = -80.0
		else:
			_music_player.volume_db = linear_to_db(vol * 0.7)

func apply_quality_preset(quality: int) -> void:
	if _sun != null:
		_sun.shadow_enabled = (quality >= 1)

func _find_files_recursive(base_dir: String, exts: Array[String], skip_dirs: Array[String] = []) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(base_dir)
	if dir == null: return out
	dir.list_dir_begin()
	var fn: String = dir.get_next()
	while fn != "":
		if not fn.begins_with("."):
			var full: String = base_dir.path_join(fn)
			if dir.current_is_dir():
				if base_dir != "res://" and not skip_dirs.has(fn.to_lower()):
					out.append_array(_find_files_recursive(full, exts, skip_dirs))
			elif not fn.ends_with(".import"):
				var ext: String = fn.get_extension().to_lower()
				if exts.has(ext):
					out.append(full)
		fn = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out

func _unhandled_input(event: InputEvent) -> void:
	if _is_login_view:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_target_yaw += dx * 0.0085
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		_dragging = st.pressed
		_last_drag_x = st.position.x
	elif event is InputEventScreenDrag and _dragging:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		var dx: float = sd.position.x - _last_drag_x
		_last_drag_x = sd.position.x
		_target_yaw += dx * 0.0085

func _process(delta: float) -> void:
	if _is_login_view:
		_target_yaw += delta * 0.14
	_current_yaw = lerpf(_current_yaw, _target_yaw, minf(1.0, delta * 9.0))
	if _turntable != null:
		_turntable.rotation.y = _current_yaw

	if camera != null:
		# Login: shift camera to +X so Remy stands cleanly on LEFT-CENTER (never hidden by login card!)
		# Lobby: centered full-body Free Fire hero framing (head to boots clearly visible!)
		var want_pos: Vector3 = Vector3(0.55, 1.28, 3.85) if _is_login_view else Vector3(0.0, 1.28, 3.65)
		var want_look: Vector3 = Vector3(0.48, 0.96, 0.0) if _is_login_view else Vector3(0.0, 0.94, 0.0)
		camera.position = camera.position.lerp(want_pos, minf(1.0, delta * 5.0))
		camera.look_at(want_look, Vector3.UP)
