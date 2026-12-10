extends CanvasLayer
class_name BattleRoyaleHUD

# ==================== HABOB PRO — AAA PUBG / FREE FIRE COMBAT + MOBILE TOUCH HUD ====================
# - Top PUBG-style Tactical Compass Bar (N / NE / E / SE / S / SW / W / NW) + Safe Zone Indicator
# - Full Mobile Touch Controls (Auto-Enabled on Android/iOS + Toggleable on PC via "📱 لمس"):
#     * Floating Left Virtual Thumb Joystick + AUTO-SPRINT LOCK Ring ("🏃 جري تلقائي")!
#     * Right-half Multi-Touch Drag-to-Look Camera Aim!
#     * Dual Fire Buttons (Right Big Fire + Left Tactical Claw Fire) + Ergonomic Action Pad!
#     * Dedicated Vehicle Driving Touch Pad (Left/Right/Gas/Brake/Turbo/Exit) when in a car!
# - Full Map [M], Minimap, Floating Headshot Damage, 6x Sniper Scope & Booyah Victory Screen!

signal weapon_slot_selected(slot_idx: int)
signal fire_state_changed(held: bool)
signal ads_toggled()
signal reload_pressed()
signal sprint_toggled()
signal jump_pressed()
signal crouch_toggled()
signal grenade_pressed()
signal interact_pressed()
signal medkit_pressed()
signal camera_mode_toggled()
signal full_map_toggled()
signal back_to_lobby_pressed()
signal play_again_pressed()
signal touch_look_dragged(rel: Vector2)
signal loot_item_clicked(item_uid: String)
signal loot_take_all_pressed()

# Public live touch-input state read directly by BattleRoyaleMatch every frame!
var touch_move_vec: Vector2 = Vector2.ZERO
var touch_auto_sprint: bool = false
var touch_veh_throttle: float = 0.0
var touch_veh_steer: float = 0.0
var touch_veh_turbo: bool = false
var touch_veh_brake: bool = false

var _font: Font
var _root: Control
var _crosshair: Control
var _scope_overlay: Control
var _dmg_layer: Control
var _compass: Control
var _minimap: Control
var _full_map_panel: PanelContainer
var _full_map_canvas: Control
var _storm_vignette: ColorRect
var _hit_vignette: ColorRect

# Mobile Touch Layers
var _touch_enabled: bool = false
var _in_vehicle_ui: bool = false
var _touch_onfoot_layer: Control
var _touch_vehicle_layer: Control
var _joystick_ctrl: Control
var _joy_touch_idx: int = -1
var _look_touch_idx: int = -1
var _joy_center: Vector2 = Vector2(126.0, 560.0)
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 64.0
var _joy_active: bool = false
var _btn_left_fire: Button
var _btn_auto_sprint: Button
var _btn_interact_big: Button
var _btn_touch_toggle: Button

var _lbl_alive: Label
var _lbl_kills: Label
var _lbl_zone: Label
var _lbl_landmark: Label
var _lbl_killfeed: Label
var _lbl_toast: Label
var _toast_card: PanelContainer
var _lbl_prompt: Label
var _prompt_card: PanelContainer
var _lbl_telemetry: Label
var _telemetry_card: PanelContainer
var _lbl_weapon: Label
var _lbl_ammo: Label
var _lbl_hp: Label
var _lbl_shield: Label
var _bar_hp: ProgressBar
var _bar_shield: ProgressBar
var _btn_medkit: Button
var _btn_grenade: Button
var _slot_btns: Array[Button] = []

var _end_modal: PanelContainer
var _lbl_end_title: Label
var _lbl_end_stats: Label

# PUBG-Style Proximity Loot Panel (AirDrops, Enemy Death Boxes & Ground Loot)
var _loot_panel: PanelContainer
var _lbl_loot_title: Label
var _loot_items_box: VBoxContainer
var _last_loot_sig: String = ""

var _hit_t: float = 0.0
var _hit_is_head: bool = false
var _toast_t: float = 0.0
var _hurt_t: float = 0.0
var _is_ads: bool = false
var _is_sniper_scope: bool = false
var _in_storm: bool = false
var _hide_crosshair: bool = false

var _floating_nums: Array[Dictionary] = []
var _killfeed_lines: Array[String] = []

var _map_half: float = 400.0
var _p_pos: Vector2 = Vector2.ZERO
var _p_yaw: float = 0.0
var _zone_center: Vector2 = Vector2.ZERO
var _zone_radius: float = 360.0
var _next_zone_center: Vector2 = Vector2.ZERO
var _next_zone_radius: float = 240.0
var _plane_a: Vector2 = Vector2.ZERO
var _plane_b: Vector2 = Vector2.ZERO
var _plane_pos: Vector2 = Vector2.ZERO
var _plane_active: bool = false
var _bot_blips: Array[Vector2] = []
var _veh_blips: Array[Vector2] = []
var _loot_blips: Array[Vector2] = []
var _airdrop_blips: Array[Vector2] = []

func setup(font: Font) -> void:
	layer = 14
	_font = font
	_detect_initial_touch_mode()

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	if _font != null:
		th.default_font = _font
	th.default_font_size = 13
	_root.theme = th
	add_child(_root)

	# 0. Vignettes
	_storm_vignette = ColorRect.new()
	_storm_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_storm_vignette.color = Color(0.85, 0.42, 0.08, 0.0)
	_storm_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_storm_vignette)

	_hit_vignette = ColorRect.new()
	_hit_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_vignette.color = Color(0.90, 0.08, 0.08, 0.0)
	_hit_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hit_vignette)

	# 1. Floating Damage Layer, Scope & Crosshair
	_dmg_layer = Control.new(); _dmg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_dmg_layer)

	_scope_overlay = Control.new(); _scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; _scope_overlay.visible = false
	_scope_overlay.draw.connect(_draw_scope); _root.add_child(_scope_overlay)

	_crosshair = Control.new(); _crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair); _root.add_child(_crosshair)

	# 2. TOP-CENTER: PUBG-STYLE TACTICAL COMPASS BAR + ZONE TIMER
	var tc_box := VBoxContainer.new()
	tc_box.anchor_left = 0.5; tc_box.anchor_right = 0.5
	tc_box.offset_left = -220; tc_box.offset_right = 220
	tc_box.offset_top = 8; tc_box.offset_bottom = 128
	tc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_box.add_theme_constant_override("separation", 4)
	_root.add_child(tc_box)

	var comp_card := _mk_card(Color(0.05, 0.06, 0.09, 0.78), Color(0.95, 0.74, 0.22, 0.65), 10)
	comp_card.custom_minimum_size = Vector2(0, 30)
	_compass = Control.new(); _compass.custom_minimum_size = Vector2(410, 22)
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.draw.connect(_draw_compass)
	comp_card.add_child(_compass)
	tc_box.add_child(comp_card)

	var zone_card := _mk_card(Color(0.06, 0.07, 0.10, 0.84), Color(0.98, 0.62, 0.14, 0.88), 10)
	_lbl_zone = Label.new()
	_lbl_zone.text = "✈ جاري التحليق فوق غرب السودان..."
	_lbl_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_zone.add_theme_font_size_override("font_size", 12)
	_lbl_zone.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
	zone_card.add_child(_lbl_zone)
	tc_box.add_child(zone_card)

	_toast_card = _mk_card(Color(0.06, 0.08, 0.12, 0.90), Color(1.0, 0.78, 0.22, 0.92), 12)
	_toast_card.visible = false
	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 14)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.42))
	_toast_card.add_child(_lbl_toast)
	tc_box.add_child(_toast_card)

	# 3. TOP-LEFT: LIVE RADAR MINIMAP + LANDMARK + UTILITY BUTTONS
	var tl_box := VBoxContainer.new()
	tl_box.position = Vector2(14, 12)
	tl_box.add_theme_constant_override("separation", 5)
	_root.add_child(tl_box)

	var map_frame := _mk_card(Color(0.06, 0.07, 0.10, 0.92), Color(0.98, 0.74, 0.22, 0.92), 12)
	map_frame.custom_minimum_size = Vector2(166, 166)
	_minimap = Control.new(); _minimap.custom_minimum_size = Vector2(150, 150)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	map_frame.add_child(_minimap)
	tl_box.add_child(map_frame)

	_lbl_landmark = Label.new()
	_lbl_landmark.text = "📍 سماء غرب السودان"
	_lbl_landmark.add_theme_font_size_override("font_size", 12)
	_lbl_landmark.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	tl_box.add_child(_lbl_landmark)

	var mini_btns := HBoxContainer.new()
	mini_btns.add_theme_constant_override("separation", 4)
	mini_btns.add_child(_mk_btn("⬅ لوبي", Color(0.56, 0.14, 0.14, 0.92), Color(1.0, 0.42, 0.36), func(): back_to_lobby_pressed.emit()))
	mini_btns.add_child(_mk_btn("🗺 M", Color(0.18, 0.34, 0.18, 0.92), Color(0.46, 0.92, 0.52), func(): full_map_toggled.emit()))
	mini_btns.add_child(_mk_btn("👁 V", Color(0.14, 0.26, 0.44, 0.92), Color(0.46, 0.82, 1.0), func(): camera_mode_toggled.emit()))
	_btn_touch_toggle = _mk_btn("📱 لمس", Color(0.28, 0.20, 0.08, 0.92), Color(1.0, 0.80, 0.24), _toggle_touch_hud)
	mini_btns.add_child(_btn_touch_toggle)
	tl_box.add_child(mini_btns)

	# 4. TOP-RIGHT: PUBG SPLIT ALIVE / KILLS BADGE + KILL FEED
	var tr_box := VBoxContainer.new()
	tr_box.anchor_left = 1.0; tr_box.anchor_right = 1.0
	tr_box.offset_left = -275; tr_box.offset_right = -14
	tr_box.offset_top = 12; tr_box.offset_bottom = 190
	tr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_box.add_theme_constant_override("separation", 6)
	_root.add_child(tr_box)

	var badge_card := _mk_card(Color(0.06, 0.07, 0.10, 0.90), Color(0.98, 0.74, 0.20, 0.88), 12)
	var b_row := HBoxContainer.new()
	b_row.alignment = BoxContainer.ALIGNMENT_CENTER
	b_row.add_theme_constant_override("separation", 14)
	badge_card.add_child(b_row)

	_lbl_alive = Label.new(); _lbl_alive.text = "👥 الأحياء: 21"
	_lbl_alive.add_theme_font_size_override("font_size", 14)
	_lbl_alive.add_theme_color_override("font_color", Color.WHITE)
	b_row.add_child(_lbl_alive)

	var sep := Label.new(); sep.text = "|"; sep.add_theme_color_override("font_color", Color(0.98, 0.74, 0.22))
	b_row.add_child(sep)

	_lbl_kills = Label.new(); _lbl_kills.text = "💀 القتلى: 0"
	_lbl_kills.add_theme_font_size_override("font_size", 14)
	_lbl_kills.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	b_row.add_child(_lbl_kills)
	tr_box.add_child(badge_card)

	_lbl_killfeed = Label.new()
	_lbl_killfeed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_killfeed.add_theme_font_size_override("font_size", 11)
	_lbl_killfeed.add_theme_color_override("font_color", Color(1.0, 0.92, 0.74, 0.94))
	tr_box.add_child(_lbl_killfeed)

	# 5. DYNAMIC INTERACT / JUMP / DRIVE PROMPT + TELEMETRY (Altitude / Speed)
	_telemetry_card = _mk_card(Color(0.05, 0.07, 0.11, 0.88), Color(0.36, 0.84, 1.0, 0.92), 12)
	_telemetry_card.anchor_left = 0.5; _telemetry_card.anchor_right = 0.5
	_telemetry_card.anchor_top = 0.60; _telemetry_card.anchor_bottom = 0.60
	_telemetry_card.offset_left = -150; _telemetry_card.offset_right = 150
	_telemetry_card.offset_top = -18; _telemetry_card.offset_bottom = 24
	_telemetry_card.visible = false
	_lbl_telemetry = Label.new()
	_lbl_telemetry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_telemetry.add_theme_font_size_override("font_size", 15)
	_lbl_telemetry.add_theme_color_override("font_color", Color(0.54, 0.92, 1.0))
	_telemetry_card.add_child(_lbl_telemetry)
	_root.add_child(_telemetry_card)

	_prompt_card = _mk_card(Color(0.08, 0.10, 0.14, 0.92), Color(1.0, 0.78, 0.18, 0.98), 14)
	_prompt_card.anchor_left = 0.5; _prompt_card.anchor_right = 0.5
	_prompt_card.anchor_top = 0.70; _prompt_card.anchor_bottom = 0.70
	_prompt_card.offset_left = -205; _prompt_card.offset_right = 205
	_prompt_card.offset_top = -22; _prompt_card.offset_bottom = 28
	_prompt_card.visible = false
	_btn_interact_big = Button.new()
	_btn_interact_big.flat = true
	_btn_interact_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_btn_interact_big.pressed.connect(func(): interact_pressed.emit())
	_prompt_card.add_child(_btn_interact_big)
	_lbl_prompt = Label.new()
	_lbl_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_prompt.add_theme_font_size_override("font_size", 16)
	_lbl_prompt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.34))
	_prompt_card.add_child(_lbl_prompt)
	_root.add_child(_prompt_card)

	# 6. BOTTOM-CENTER: PUBG-STYLE VITALS (SHIELD + HP + ITEMS) + 4 SLEEK WEAPON SLOTS
	var bc_box := VBoxContainer.new()
	bc_box.anchor_left = 0.5; bc_box.anchor_right = 0.5
	bc_box.anchor_top = 1.0; bc_box.anchor_bottom = 1.0
	bc_box.offset_left = -268; bc_box.offset_right = 268
	bc_box.offset_top = -142; bc_box.offset_bottom = -10
	bc_box.add_theme_constant_override("separation", 5)
	_root.add_child(bc_box)

	# Shield & HP Card
	var vit_card := _mk_card(Color(0.05, 0.06, 0.09, 0.86), Color(0.45, 0.54, 0.66, 0.70), 11)
	var vv := VBoxContainer.new(); vv.add_theme_constant_override("separation", 3)
	vit_card.add_child(vv)

	var v_top := HBoxContainer.new(); v_top.add_theme_constant_override("separation", 10)
	_lbl_hp = Label.new(); _lbl_hp.text = "❤ 100"; _lbl_hp.add_theme_font_size_override("font_size", 12)
	_lbl_hp.add_theme_color_override("font_color", Color(0.42, 0.98, 0.56))
	v_top.add_child(_lbl_hp)

	_lbl_shield = Label.new(); _lbl_shield.text = "🛡 50"; _lbl_shield.add_theme_font_size_override("font_size", 12)
	_lbl_shield.add_theme_color_override("font_color", Color(0.44, 0.86, 1.0))
	v_top.add_child(_lbl_shield)

	var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v_top.add_child(spacer)

	_lbl_weapon = Label.new(); _lbl_weapon.text = "كلاش AK-47"; _lbl_weapon.add_theme_font_size_override("font_size", 13)
	_lbl_weapon.add_theme_color_override("font_color", Color.WHITE); v_top.add_child(_lbl_weapon)

	_lbl_ammo = Label.new(); _lbl_ammo.text = "30 / 120"; _lbl_ammo.add_theme_font_size_override("font_size", 15)
	_lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34)); v_top.add_child(_lbl_ammo)
	vv.add_child(v_top)

	_bar_shield = _mk_bar(Color(0.24, 0.72, 0.98), 100.0, 50.0, 6)
	vv.add_child(_bar_shield)
	_bar_hp = _mk_bar(Color(0.24, 0.88, 0.40), 100.0, 100.0, 11)
	vv.add_child(_bar_hp)
	bc_box.add_child(vit_card)

	# 4 Weapon Slots + Medkit & Grenade Quick Buttons
	var slots_row := HBoxContainer.new(); slots_row.add_theme_constant_override("separation", 5)
	bc_box.add_child(slots_row)

	var slot_names: Array[String] = ["[1] كلاش AK-47", "[2] شوتقن M870", "[3] قناصة باريت", "[4] ريفولفر .44"]
	for i in range(4):
		var s_idx: int = i
		var sb := _mk_btn(slot_names[i], Color(0.10, 0.12, 0.16, 0.90), Color(0.45, 0.52, 0.62), func(): weapon_slot_selected.emit(s_idx))
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots_row.add_child(sb)
		_slot_btns.append(sb)

	var util_row := HBoxContainer.new(); util_row.add_theme_constant_override("separation", 6)
	bc_box.add_child(util_row)
	_btn_medkit = _mk_btn("🏥 إسعاف (H) [2]", Color(0.12, 0.44, 0.22, 0.94), Color(0.42, 0.96, 0.56), func(): medkit_pressed.emit())
	_btn_medkit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; util_row.add_child(_btn_medkit)
	_btn_grenade = _mk_btn("💣 قنبلة (G) [3]", Color(0.50, 0.24, 0.10, 0.94), Color(1.0, 0.62, 0.26), func(): grenade_pressed.emit())
	_btn_grenade.size_flags_horizontal = Control.SIZE_EXPAND_FILL; util_row.add_child(_btn_grenade)

	# 7. MOBILE TOUCH CONTROLS LAYER (VIRTUAL JOYSTICK + AUTO-SPRINT LOCK + CLAW FIRE + DRIVING PAD)
	_build_mobile_touch_controls()
	_refresh_touch_visibility()

	_build_proximity_loot_panel()
	_build_full_map_overlay()
	_build_end_modal()

func _detect_initial_touch_mode() -> void:
	var cfg := ConfigFile.new()
	var mode: int = 0
	if cfg.load("user://habob_settings.cfg") == OK:
		mode = int(cfg.get_value("habob", "touch_mode", 0))
	if mode == 1:
		_touch_enabled = true
	elif mode == 2:
		_touch_enabled = false
	else:
		_touch_enabled = (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available())

func _toggle_touch_hud() -> void:
	_touch_enabled = not _touch_enabled
	_refresh_touch_visibility()
	show_toast("📱 تم تشغيل جويستيك وأزرار الموبايل!" if _touch_enabled else "🖥 وضع الكيبورد والماوس")

func set_vehicle_ui_mode(in_vehicle: bool) -> void:
	_in_vehicle_ui = in_vehicle
	touch_veh_throttle = 0.0; touch_veh_steer = 0.0; touch_veh_turbo = false; touch_veh_brake = false
	if in_vehicle:
		touch_move_vec = Vector2.ZERO; touch_auto_sprint = false
	_refresh_touch_visibility()

func _refresh_touch_visibility() -> void:
	if _touch_onfoot_layer != null:
		_touch_onfoot_layer.visible = (_touch_enabled and not _in_vehicle_ui)
	if _touch_vehicle_layer != null:
		_touch_vehicle_layer.visible = (_touch_enabled and _in_vehicle_ui)
	if _btn_touch_toggle != null:
		_btn_touch_toggle.modulate = Color(0.45, 1.0, 0.56) if _touch_enabled else Color(0.85, 0.85, 0.85)

func _build_mobile_touch_controls() -> void:
	# ---- A. ON-FOOT TOUCH LAYER (Joystick + Auto-Sprint + Dual Fire + Action Arc) ----
	_touch_onfoot_layer = Control.new()
	_touch_onfoot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_onfoot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_touch_onfoot_layer)

	# Virtual Joystick Canvas (Drawn dynamically with Auto-Sprint lock ring!)
	_joystick_ctrl = Control.new()
	_joystick_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joystick_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joystick_ctrl.draw.connect(_draw_joystick)
	_touch_onfoot_layer.add_child(_joystick_ctrl)

	# Dedicated Auto-Sprint Toggle Button right above the Left Joystick
	_btn_auto_sprint = _mk_round_btn("🏃\nتلقائي", Color(0.14, 0.22, 0.16, 0.85), Color(0.98, 0.78, 0.22), 54)
	_btn_auto_sprint.anchor_top = 1.0; _btn_auto_sprint.anchor_bottom = 1.0
	_btn_auto_sprint.offset_left = 98; _btn_auto_sprint.offset_right = 154
	_btn_auto_sprint.offset_top = -275; _btn_auto_sprint.offset_bottom = -219
	_btn_auto_sprint.pressed.connect(func():
		touch_auto_sprint = not touch_auto_sprint
		_btn_auto_sprint.modulate = Color(0.42, 1.0, 0.55) if touch_auto_sprint else Color.WHITE
		show_toast("🏃 الجري التلقائي: مفعل" if touch_auto_sprint else "🏃 الجري التلقائي: متوقف")
	)
	_touch_onfoot_layer.add_child(_btn_auto_sprint)

	# Secondary Left-Thumb Fire Button (PUBG / Free Fire Claw Style!)
	_btn_left_fire = _mk_round_btn("🔥", Color(0.86, 0.22, 0.14, 0.88), Color(1.0, 0.84, 0.30), 64)
	_btn_left_fire.anchor_top = 1.0; _btn_left_fire.anchor_bottom = 1.0
	_btn_left_fire.offset_left = 22; _btn_left_fire.offset_right = 86
	_btn_left_fire.offset_top = -315; _btn_left_fire.offset_bottom = -251
	_btn_left_fire.button_down.connect(func(): fire_state_changed.emit(true))
	_btn_left_fire.button_up.connect(func(): fire_state_changed.emit(false))
	_touch_onfoot_layer.add_child(_btn_left_fire)

	# Right-Thumb Ergonomic PUBG Combat Arc!
	# Big Main Fire Button
	var r_fire := _mk_round_btn("🔥\nنار", Color(0.88, 0.20, 0.12, 0.92), Color(1.0, 0.86, 0.32), 86)
	r_fire.anchor_left = 1.0; r_fire.anchor_right = 1.0
	r_fire.anchor_top = 1.0; r_fire.anchor_bottom = 1.0
	r_fire.offset_left = -182; r_fire.offset_right = -96
	r_fire.offset_top = -172; r_fire.offset_bottom = -86
	r_fire.button_down.connect(func(): fire_state_changed.emit(true))
	r_fire.button_up.connect(func(): fire_state_changed.emit(false))
	_touch_onfoot_layer.add_child(r_fire)

	# Scope / ADS
	var r_ads := _mk_round_btn("🎯\nسكوب", Color(0.14, 0.34, 0.58, 0.90), Color(0.48, 0.86, 1.0), 62)
	r_ads.anchor_left = 1.0; r_ads.anchor_right = 1.0
	r_ads.anchor_top = 1.0; r_ads.anchor_bottom = 1.0
	r_ads.offset_left = -82; r_ads.offset_right = -20
	r_ads.offset_top = -250; r_ads.offset_bottom = -188
	r_ads.pressed.connect(func(): ads_toggled.emit())
	_touch_onfoot_layer.add_child(r_ads)

	# Jump
	var r_jmp := _mk_round_btn("⬆\nقفز", Color(0.24, 0.26, 0.42, 0.88), Color(0.84, 0.86, 0.96), 56)
	r_jmp.anchor_left = 1.0; r_jmp.anchor_right = 1.0
	r_jmp.anchor_top = 1.0; r_jmp.anchor_bottom = 1.0
	r_jmp.offset_left = -80; r_jmp.offset_right = -24
	r_jmp.offset_top = -176; r_jmp.offset_bottom = -120
	r_jmp.pressed.connect(func(): jump_pressed.emit())
	_touch_onfoot_layer.add_child(r_jmp)

	# Crouch
	var r_cr := _mk_round_btn("⬇\nانحناء", Color(0.22, 0.24, 0.30, 0.88), Color(0.84, 0.86, 0.96), 56)
	r_cr.anchor_left = 1.0; r_cr.anchor_right = 1.0
	r_cr.anchor_top = 1.0; r_cr.anchor_bottom = 1.0
	r_cr.offset_left = -80; r_cr.offset_right = -24
	r_cr.offset_top = -108; r_cr.offset_bottom = -52
	r_cr.pressed.connect(func(): crouch_toggled.emit())
	_touch_onfoot_layer.add_child(r_cr)

	# Reload
	var r_rel := _mk_round_btn("🔄\nتعمير", Color(0.16, 0.40, 0.22, 0.90), Color(0.46, 0.96, 0.56), 56)
	r_rel.anchor_left = 1.0; r_rel.anchor_right = 1.0
	r_rel.anchor_top = 1.0; r_rel.anchor_bottom = 1.0
	r_rel.offset_left = -164; r_rel.offset_right = -108
	r_rel.offset_top = -246; r_rel.offset_bottom = -190
	r_rel.pressed.connect(func(): reload_pressed.emit())
	_touch_onfoot_layer.add_child(r_rel)

	# ---- B. VEHICLE DRIVING TOUCH LAYER (PUBG Mobile Style!) ----
	_touch_vehicle_layer = Control.new()
	_touch_vehicle_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_vehicle_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_vehicle_layer.visible = false
	_root.add_child(_touch_vehicle_layer)

	# Left Steering Pad (< Left | Right >)
	var v_left := _mk_round_btn("◀", Color(0.12, 0.18, 0.26, 0.90), Color(0.46, 0.86, 1.0), 74)
	v_left.anchor_top = 1.0; v_left.anchor_bottom = 1.0
	v_left.offset_left = 26; v_left.offset_right = 100; v_left.offset_top = -140; v_left.offset_bottom = -66
	v_left.button_down.connect(func(): touch_veh_steer = 1.0)
	v_left.button_up.connect(func(): if touch_veh_steer > 0.0: touch_veh_steer = 0.0)
	_touch_vehicle_layer.add_child(v_left)

	var v_right := _mk_round_btn("▶", Color(0.12, 0.18, 0.26, 0.90), Color(0.46, 0.86, 1.0), 74)
	v_right.anchor_top = 1.0; v_right.anchor_bottom = 1.0
	v_right.offset_left = 114; v_right.offset_right = 188; v_right.offset_top = -140; v_right.offset_bottom = -66
	v_right.button_down.connect(func(): touch_veh_steer = -1.0)
	v_right.button_up.connect(func(): if touch_veh_steer < 0.0: touch_veh_steer = 0.0)
	_touch_vehicle_layer.add_child(v_right)

	# Right Gas / Reverse / Turbo / Exit
	var v_gas := _mk_round_btn("⬆\nبنزين", Color(0.16, 0.50, 0.24, 0.92), Color(0.48, 0.98, 0.58), 78)
	v_gas.anchor_left = 1.0; v_gas.anchor_right = 1.0; v_gas.anchor_top = 1.0; v_gas.anchor_bottom = 1.0
	v_gas.offset_left = -104; v_gas.offset_right = -26; v_gas.offset_top = -158; v_gas.offset_bottom = -80
	v_gas.button_down.connect(func(): touch_veh_throttle = 1.0)
	v_gas.button_up.connect(func(): if touch_veh_throttle > 0.0: touch_veh_throttle = 0.0)
	_touch_vehicle_layer.add_child(v_gas)

	var v_rev := _mk_round_btn("⬇\nفرامل", Color(0.56, 0.16, 0.14, 0.92), Color(1.0, 0.46, 0.42), 68)
	v_rev.anchor_left = 1.0; v_rev.anchor_right = 1.0; v_rev.anchor_top = 1.0; v_rev.anchor_bottom = 1.0
	v_rev.offset_left = -188; v_rev.offset_right = -120; v_rev.offset_top = -132; v_rev.offset_bottom = -64
	v_rev.button_down.connect(func(): touch_veh_throttle = -1.0; touch_veh_brake = true)
	v_rev.button_up.connect(func(): if touch_veh_throttle < 0.0: touch_veh_throttle = 0.0; touch_veh_brake = false)
	_touch_vehicle_layer.add_child(v_rev)

	var v_turbo := _mk_round_btn("🔥\nتيربو", Color(0.86, 0.44, 0.06, 0.94), Color(1.0, 0.88, 0.34), 60)
	v_turbo.anchor_left = 1.0; v_turbo.anchor_right = 1.0; v_turbo.anchor_top = 1.0; v_turbo.anchor_bottom = 1.0
	v_turbo.offset_left = -96; v_turbo.offset_right = -36; v_turbo.offset_top = -234; v_turbo.offset_bottom = -174
	v_turbo.button_down.connect(func(): touch_veh_turbo = true; touch_veh_throttle = 1.0)
	v_turbo.button_up.connect(func(): touch_veh_turbo = false; touch_veh_throttle = 0.0)
	_touch_vehicle_layer.add_child(v_turbo)

	var v_exit := _mk_round_btn("🚪\nنزول", Color(0.48, 0.14, 0.18, 0.94), Color(1.0, 0.62, 0.38), 58)
	v_exit.anchor_left = 1.0; v_exit.anchor_right = 1.0; v_exit.anchor_top = 1.0; v_exit.anchor_bottom = 1.0
	v_exit.offset_left = -182; v_exit.offset_right = -124; v_exit.offset_top = -216; v_exit.offset_bottom = -158
	v_exit.pressed.connect(func(): interact_pressed.emit())
	_touch_vehicle_layer.add_child(v_exit)

func _input(event: InputEvent) -> void:
	if not _touch_enabled or _end_modal.visible or _full_map_panel.visible:
		return
	var vp_size: Vector2 = _root.get_viewport_rect().size
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			# Left-bottom half -> Virtual Thumb Joystick (when not driving)
			if not _in_vehicle_ui and st.position.x < vp_size.x * 0.44 and st.position.y > vp_size.y * 0.36 and _joy_touch_idx == -1:
				_joy_touch_idx = st.index
				_joy_center = st.position
				_joy_knob = Vector2.ZERO
				_joy_active = true
				touch_auto_sprint = false
				_btn_auto_sprint.modulate = Color.WHITE
				_joystick_ctrl.queue_redraw()
			# Right half -> Camera Look Touch Drag (ignore if tapping inside open Loot Panel!)
			elif st.position.x >= vp_size.x * 0.44 and _look_touch_idx == -1:
				if _loot_panel == null or not _loot_panel.visible or not _loot_panel.get_global_rect().has_point(st.position):
					_look_touch_idx = st.index
		else:
			if st.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_joy_active = false
				_joy_knob = Vector2.ZERO
				if not touch_auto_sprint:
					touch_move_vec = Vector2.ZERO
				_joystick_ctrl.queue_redraw()
			elif st.index == _look_touch_idx:
				_look_touch_idx = -1
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _joy_touch_idx:
			var diff: Vector2 = sd.position - _joy_center
			var dist: float = diff.length()
			# Auto-Sprint Lock Zone! Push straight up past 1.35 * radius!
			if diff.y < -_joy_radius * 1.32 and absf(diff.x) < _joy_radius * 0.65:
				touch_auto_sprint = true
				_btn_auto_sprint.modulate = Color(0.42, 1.0, 0.55)
			elif diff.y > -_joy_radius * 0.75:
				touch_auto_sprint = false
				_btn_auto_sprint.modulate = Color.WHITE
			if dist > _joy_radius:
				diff = diff.normalized() * _joy_radius
			_joy_knob = diff
			touch_move_vec = diff / _joy_radius
			_joystick_ctrl.queue_redraw()
		elif sd.index == _look_touch_idx:
			touch_look_dragged.emit(sd.relative)

func _draw_joystick() -> void:
	if not _touch_enabled or _in_vehicle_ui:
		return
	var vp: Vector2 = _joystick_ctrl.size
	var base_c: Vector2 = _joy_center if _joy_active else Vector2(126.0, vp.y - 128.0)

	# Outer sleek ring
	_joystick_ctrl.draw_circle(base_c, _joy_radius, Color(0.06, 0.08, 0.12, 0.42))
	_joystick_ctrl.draw_arc(base_c, _joy_radius, 0.0, TAU, 36, Color(1.0, 0.82, 0.28, 0.72), 2.5)

	# Auto-Sprint Lock Indicator above joystick when dragging forward
	if _joy_active:
		var lock_p: Vector2 = base_c + Vector2(0.0, -_joy_radius * 1.40)
		var l_col: Color = Color(0.32, 1.0, 0.48, 0.95) if touch_auto_sprint else Color(1.0, 0.82, 0.28, 0.65)
		_joystick_ctrl.draw_circle(lock_p, 16.0, Color(0.05, 0.08, 0.10, 0.75))
		_joystick_ctrl.draw_arc(lock_p, 16.0, 0.0, TAU, 20, l_col, 2.2)

	# Inner Thumb Knob
	var knob_p: Vector2 = base_c + (_joy_knob if _joy_active else Vector2.ZERO)
	_joystick_ctrl.draw_circle(knob_p, 26.0, Color(1.0, 0.80, 0.24, 0.85) if _joy_active else Color(1.0, 1.0, 1.0, 0.52))
	_joystick_ctrl.draw_arc(knob_p, 26.0, 0.0, TAU, 24, Color.WHITE, 2.0)

func _draw_compass() -> void:
	var s: Vector2 = _compass.size
	var cx: float = s.x * 0.5
	var heading_deg: float = fposmod(rad_to_deg(-_p_yaw), 360.0)
	var px_per_deg: float = 2.6

	var dirs: Dictionary = {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg in range(0, 360, 15):
		var delta_d: float = fposmod(float(deg) - heading_deg + 540.0, 360.0) - 180.0
		if absf(delta_d) > 75.0:
			continue
		var x: float = cx + delta_d * px_per_deg
		var is_major: bool = dirs.has(deg)
		var col: Color = Color(1.0, 0.82, 0.24) if deg == 0 else (Color.WHITE if is_major else Color(0.70, 0.76, 0.84, 0.6))
		_compass.draw_line(Vector2(x, 0.0), Vector2(x, 7.0 if is_major else 4.0), col, 2.0 if is_major else 1.0)
		if is_major and _font != null:
			_compass.draw_string(_font, Vector2(x - 10.0, 20.0), str(dirs[deg]), HORIZONTAL_ALIGNMENT_CENTER, 20, 11, col)

	# Center downward caret
	_compass.draw_colored_polygon(PackedVector2Array([
		Vector2(cx, 5.0), Vector2(cx - 5.0, 0.0), Vector2(cx + 5.0, 0.0)
	]), Color(1.0, 0.78, 0.18))

func _build_full_map_overlay() -> void:
	_full_map_panel = _mk_card(Color(0.05, 0.07, 0.10, 0.96), Color(0.98, 0.76, 0.22, 0.98), 16)
	_full_map_panel.anchor_left = 0.5; _full_map_panel.anchor_right = 0.5
	_full_map_panel.anchor_top = 0.5; _full_map_panel.anchor_bottom = 0.5
	_full_map_panel.offset_left = -255; _full_map_panel.offset_right = 255
	_full_map_panel.offset_top = -255; _full_map_panel.offset_bottom = 255
	_full_map_panel.visible = false
	_root.add_child(_full_map_panel)

	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6)
	_full_map_panel.add_child(v)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "🗺 خريطة غرب السودان الكبرى (800×800m) — M للإغلاق"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	hdr.add_child(title)
	hdr.add_child(_mk_btn("✖", Color(0.62, 0.16, 0.16, 0.95), Color(1.0, 0.42, 0.38), func(): full_map_toggled.emit()))
	v.add_child(hdr)

	_full_map_canvas = Control.new()
	_full_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full_map_canvas.draw.connect(_draw_full_map)
	v.add_child(_full_map_canvas)

func _build_end_modal() -> void:
	_end_modal = _mk_card(Color(0.05, 0.06, 0.10, 0.96), Color(0.98, 0.78, 0.22, 1.0), 18)
	_end_modal.anchor_left = 0.5; _end_modal.anchor_right = 0.5
	_end_modal.anchor_top = 0.5; _end_modal.anchor_bottom = 0.5
	_end_modal.offset_left = -255; _end_modal.offset_right = 255
	_end_modal.offset_top = -180; _end_modal.offset_bottom = 180
	_end_modal.visible = false
	_root.add_child(_end_modal)

	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14)
	_end_modal.add_child(v)

	_lbl_end_title = Label.new()
	_lbl_end_title.text = "🏆 بويا! • BOOYAH!"
	_lbl_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_end_title.add_theme_font_size_override("font_size", 28)
	_lbl_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	v.add_child(_lbl_end_title)

	_lbl_end_stats = Label.new()
	_lbl_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_end_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_end_stats.add_theme_font_size_override("font_size", 16)
	_lbl_end_stats.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_lbl_end_stats)

	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var b_again := _mk_btn("🔥 معركة جديدة", Color(0.88, 0.48, 0.06, 0.98), Color(1.0, 0.88, 0.36), func(): play_again_pressed.emit())
	b_again.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_again.custom_minimum_size = Vector2(0, 48)
	row.add_child(b_again)

	var b_lobby := _mk_btn("⬅ العودة للوبي", Color(0.16, 0.24, 0.36, 0.96), Color(0.46, 0.82, 1.0), func(): back_to_lobby_pressed.emit())
	b_lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_lobby.custom_minimum_size = Vector2(0, 48)
	row.add_child(b_lobby)

func toggle_full_map() -> bool:
	_full_map_panel.visible = not _full_map_panel.visible
	if _full_map_panel.visible:
		_full_map_canvas.queue_redraw()
	return _full_map_panel.visible

func set_prompt(txt: String) -> void:
	_prompt_card.visible = (txt != "")
	_lbl_prompt.text = txt

func set_telemetry(txt: String) -> void:
	_telemetry_card.visible = (txt != "")
	_lbl_telemetry.text = txt

func set_crosshair_hidden(hidden: bool) -> void:
	_hide_crosshair = hidden
	_crosshair.queue_redraw()

func show_match_result(victory: bool, rank: int, total: int, kills: int, headshots: int, gold: int, xp: int) -> void:
	_full_map_panel.visible = false
	if _loot_panel != null: _loot_panel.visible = false
	_end_modal.visible = true
	if victory:
		_lbl_end_title.text = "🏆 بويا! — نصرة هَبوب 🏆"
		_lbl_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	else:
		_lbl_end_title.text = "💀 تم إقصاؤك • المركز #%d" % rank
		_lbl_end_title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.30))
	_lbl_end_stats.text = "الترتيب: #%d من %d\nالقتلى: %d  •  إصابات الرأس: %d\n\nالمكافآت المضافة لحسابك:\n🪙 +%d ذهب   |   ⭐ +%d XP" % [
		rank, total, kills, headshots, gold, xp
	]

func update_vitals(hp: float, shield: float, medkits: int, grenades: int, healing_t: float) -> void:
	_bar_hp.value = clampf(hp, 0.0, 100.0)
	_bar_shield.value = clampf(shield, 0.0, 100.0)
	_lbl_hp.text = "❤ %d" % int(ceil(hp))
	_lbl_shield.text = "🛡 %d" % int(ceil(shield))
	var hp_col: Color = Color(0.24, 0.88, 0.40) if hp > 50.0 else (Color(1.0, 0.78, 0.16) if hp > 25.0 else Color(0.96, 0.20, 0.18))
	var fg := _bar_hp.get_theme_stylebox("fill") as StyleBoxFlat
	if fg != null: fg.bg_color = hp_col
	_btn_medkit.text = ("🏥 جاري الإسعاف (%.1f)..." % healing_t) if healing_t > 0.0 else ("🏥 إسعاف (H) [%d]" % medkits)
	_btn_grenade.text = "💣 قنبلة (G) [%d]" % grenades

func update_match_counters(alive: int, kills: int, zone_txt: String, landmark: String, in_storm: bool) -> void:
	_lbl_alive.text = "👥 الأحياء: %d" % alive
	_lbl_kills.text = "💀 القتلى: %d" % kills
	_lbl_zone.text = zone_txt
	_lbl_landmark.text = "📍 " + landmark
	_in_storm = in_storm

func update_maps(p_pos: Vector2, p_yaw: float, zc: Vector2, zr: float, nzc: Vector2, nzr: float,
		pa: Vector2, pb: Vector2, pcur: Vector2, p_act: bool,
		bots: Array[Vector2], vehs: Array[Vector2], loots: Array[Vector2], drops: Array[Vector2]) -> void:
	_p_pos = p_pos; _p_yaw = p_yaw
	_zone_center = zc; _zone_radius = zr
	_next_zone_center = nzc; _next_zone_radius = nzr
	_plane_a = pa; _plane_b = pb; _plane_pos = pcur; _plane_active = p_act
	_bot_blips = bots; _veh_blips = vehs; _loot_blips = loots; _airdrop_blips = drops
	_compass.queue_redraw()
	_minimap.queue_redraw()
	if _full_map_panel.visible:
		_full_map_canvas.queue_redraw()

func update_weapon_ui(w_name: String, mag: int, reserve: int, active_idx: int, is_reloading: bool) -> void:
	_lbl_weapon.text = w_name
	if active_idx < 0:
		_lbl_ammo.text = "-- / --"
	else:
		_lbl_ammo.text = "جاري التعمير..." if is_reloading else ("%d / %d" % [mag, reserve])
	for i in range(_slot_btns.size()):
		if i == active_idx:
			_slot_btns[i].modulate = Color(1.0, 0.90, 0.34)
		else:
			_slot_btns[i].modulate = Color(0.72, 0.76, 0.82)

func update_slot_labels(weapons_runtime: Array, owned_slots: Array) -> void:
	for i in range(mini(_slot_btns.size(), weapons_runtime.size())):
		var owned: bool = (i < owned_slots.size() and bool(owned_slots[i]))
		if owned:
			_slot_btns[i].text = "[%d] %s" % [i + 1, str((weapons_runtime[i] as Dictionary)["name"])]
		else:
			_slot_btns[i].text = "[%d] فارغ" % (i + 1)

func set_aim_state(ads: bool, sniper_scope: bool) -> void:
	_is_ads = ads; _is_sniper_scope = sniper_scope
	_scope_overlay.visible = sniper_scope
	_scope_overlay.queue_redraw()
	_crosshair.queue_redraw()

func flash_player_hurt() -> void:
	_hurt_t = 0.32

func push_killfeed(line: String) -> void:
	_killfeed_lines.append(line)
	if _killfeed_lines.size() > 4:
		_killfeed_lines.remove_at(0)
	_lbl_killfeed.text = "\n".join(_killfeed_lines)

func show_hit(screen_pos: Vector2, dmg: int, is_head: bool, killed: bool, victim_name: String) -> void:
	_hit_t = 0.22; _hit_is_head = is_head
	_crosshair.queue_redraw()

	var lbl := Label.new()
	lbl.text = ("💀 -%d HEADSHOT!" % dmg) if is_head else ("-%d" % dmg)
	lbl.add_theme_font_size_override("font_size", 24 if is_head else 18)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.18, 0.16) if is_head else Color(1.0, 0.96, 0.82))
	lbl.position = screen_pos + Vector2(randf_range(-18.0, 18.0), -20.0)
	_dmg_layer.add_child(lbl)
	_floating_nums.append({"node": lbl, "t": 0.85})

	if killed:
		show_toast(("🔥 قضيت على %s (رأس!)" % victim_name) if is_head else ("✔ قضيت على %s!" % victim_name))

func show_toast(msg: String) -> void:
	_lbl_toast.text = msg; _toast_card.visible = true; _toast_t = 3.0

func _process(delta: float) -> void:
	if _hit_t > 0.0:
		_hit_t -= delta; _crosshair.queue_redraw()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0: _toast_card.visible = false
	if _hurt_t > 0.0:
		_hurt_t -= delta
		_hit_vignette.color.a = clampf(_hurt_t * 0.95, 0.0, 0.35)
	else:
		_hit_vignette.color.a = 0.0

	var target_storm_a: float = 0.22 if _in_storm else 0.0
	_storm_vignette.color.a = lerpf(_storm_vignette.color.a, target_storm_a, minf(1.0, delta * 5.0))

	for i in range(_floating_nums.size() - 1, -1, -1):
		var d: Dictionary = _floating_nums[i]
		var lbl: Label = d["node"] as Label
		var t: float = float(d["t"]) - delta
		d["t"] = t
		if is_instance_valid(lbl):
			lbl.position.y -= delta * 58.0
			lbl.modulate.a = clampf(t / 0.85, 0.0, 1.0)
		if t <= 0.0:
			if is_instance_valid(lbl): lbl.queue_free()
			_floating_nums.remove_at(i)

func _w2m(w: Vector2, s: Vector2) -> Vector2:
	var nx: float = clampf((w.x + _map_half) / (_map_half * 2.0), 0.02, 0.98)
	var ny: float = clampf((w.y + _map_half) / (_map_half * 2.0), 0.02, 0.98)
	return Vector2(nx * s.x, ny * s.y)

func _draw_map_common(ctrl: Control, show_labels: bool) -> void:
	var s: Vector2 = ctrl.size
	ctrl.draw_rect(Rect2(Vector2.ZERO, s), Color(0.28, 0.22, 0.16, 0.96))

	var c_mid: Vector2 = _w2m(Vector2.ZERO, s)
	ctrl.draw_line(Vector2(c_mid.x, 0), Vector2(c_mid.x, s.y), Color(0.16, 0.17, 0.19), 5.0 if show_labels else 2.5)
	ctrl.draw_line(Vector2(0, c_mid.y), Vector2(s.x, c_mid.y), Color(0.16, 0.17, 0.19), 5.0 if show_labels else 2.5)

	if _plane_active:
		ctrl.draw_line(_w2m(_plane_a, s), _w2m(_plane_b, s), Color(1.0, 1.0, 1.0, 0.55), 2.0)
		ctrl.draw_circle(_w2m(_plane_pos, s), 5.0 if show_labels else 3.5, Color(1.0, 1.0, 1.0))

	var nzc: Vector2 = _w2m(_next_zone_center, s)
	var nzr: float = (_next_zone_radius / (_map_half * 2.0)) * s.x
	ctrl.draw_arc(nzc, nzr, 0.0, TAU, 44, Color(1.0, 1.0, 1.0, 0.85), 1.6)

	var zc: Vector2 = _w2m(_zone_center, s)
	var zr: float = (_zone_radius / (_map_half * 2.0)) * s.x
	ctrl.draw_arc(zc, zr, 0.0, TAU, 48, Color(1.0, 0.52, 0.10, 0.96), 2.8)

	for vp in _veh_blips:
		var mvp: Vector2 = _w2m(vp, s)
		ctrl.draw_rect(Rect2(mvp - Vector2(3, 3), Vector2(6, 6)), Color(0.28, 0.82, 1.0, 0.92))

	for dp in _airdrop_blips:
		var mdp: Vector2 = _w2m(dp, s)
		ctrl.draw_circle(mdp, 5.5 if show_labels else 3.5, Color(1.0, 0.18, 0.14))
		ctrl.draw_arc(mdp, 7.5 if show_labels else 5.0, 0.0, TAU, 16, Color(1.0, 0.90, 0.25), 1.5)

	if not show_labels:
		for lp in _loot_blips:
			ctrl.draw_circle(_w2m(lp, s), 1.8, Color(0.32, 0.95, 0.45, 0.78))
	for bp in _bot_blips:
		ctrl.draw_circle(_w2m(bp, s), 3.6 if show_labels else 2.8, Color(1.0, 0.20, 0.18, 0.95))

	if show_labels and _font != null:
		var marks: Array[Array] = [
			["الفاشر", Vector2(0.0, -145.0)], ["المطار العسكري", Vector2(185.0, 0.0)],
			["واحة التبلدي", Vector2(-180.0, 0.0)], ["محطة الوقود", Vector2(0.0, 0.0)],
			["جبل مرة", Vector2(0.0, 175.0)]
		]
		for mk in marks:
			var mp: Vector2 = _w2m(mk[1] as Vector2, s)
			ctrl.draw_string(_font, mp + Vector2(-28.0, -6.0), str(mk[0]), HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1.0, 0.94, 0.65))

	var pp: Vector2 = _w2m(_p_pos, s)
	var fwd := Vector2(-sin(_p_yaw), -cos(_p_yaw))
	var right := Vector2(cos(_p_yaw), -sin(_p_yaw))
	var sc: float = 1.35 if show_labels else 1.0
	ctrl.draw_colored_polygon(PackedVector2Array([
		pp + fwd * 8.0 * sc,
		pp - fwd * 4.5 * sc + right * 4.5 * sc,
		pp - fwd * 4.5 * sc - right * 4.5 * sc
	]), Color(1.0, 0.94, 0.20))

func _draw_minimap() -> void: _draw_map_common(_minimap, false)
func _draw_full_map() -> void: _draw_map_common(_full_map_canvas, true)

func _draw_crosshair() -> void:
	if _is_sniper_scope or _end_modal.visible or _hide_crosshair or _full_map_panel.visible:
		return
	var c: Vector2 = _crosshair.size * 0.5
	var gap: float = 4.0 if _is_ads else 9.0
	var ln: float = 10.0
	var col: Color = Color(1.0, 0.22, 0.18) if (_hit_t > 0.0 and _hit_is_head) else (Color(1.0, 0.92, 0.30) if _hit_t > 0.0 else Color(1.0, 1.0, 1.0, 0.92))
	_crosshair.draw_line(c + Vector2(-gap - ln, 0), c + Vector2(-gap, 0), col, 2.2)
	_crosshair.draw_line(c + Vector2(gap, 0), c + Vector2(gap + ln, 0), col, 2.2)
	_crosshair.draw_line(c + Vector2(0, -gap - ln), c + Vector2(0, -gap), col, 2.2)
	_crosshair.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + ln), col, 2.2)
	_crosshair.draw_circle(c, 2.0, col)
	if _hit_t > 0.0:
		var hc: Color = Color(1.0, 0.16, 0.16) if _hit_is_head else Color.WHITE
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				_crosshair.draw_line(c + Vector2(sx * 5.0, sy * 5.0), c + Vector2(sx * 13.0, sy * 13.0), hc, 2.6)

func _draw_scope() -> void:
	var s: Vector2 = _scope_overlay.size
	var c: Vector2 = s * 0.5
	var r: float = minf(s.x, s.y) * 0.42
	_scope_overlay.draw_rect(Rect2(Vector2.ZERO, Vector2(c.x - r, s.y)), Color(0, 0, 0, 0.92))
	_scope_overlay.draw_rect(Rect2(Vector2(c.x + r, 0), Vector2(s.x - (c.x + r), s.y)), Color(0, 0, 0, 0.92))
	_scope_overlay.draw_arc(c, r, 0.0, TAU, 48, Color(0.05, 0.05, 0.05, 0.98), 40.0)
	_scope_overlay.draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0.1, 0.1, 0.1, 0.9), 1.5)
	_scope_overlay.draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0.1, 0.1, 0.1, 0.9), 1.5)
	_scope_overlay.draw_circle(c, 3.0, Color(1.0, 0.18, 0.14))

func _mk_bar(fill_col: Color, max_v: float, cur_v: float, h: int) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.max_value = max_v; pb.value = cur_v; pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, h)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.14, 0.16, 0.20, 0.95); bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new(); fg.bg_color = fill_col; fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg); pb.add_theme_stylebox_override("fill", fg)
	return pb

func _mk_card(bg: Color, border: Color, rad: int = 10) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(rad); sb.set_content_margin_all(6)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4); sb.shadow_size = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _mk_btn(txt: String, bg: Color, border: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt; b.custom_minimum_size = Vector2(0, 32)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(9); sb.set_content_margin_all(5)
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.16)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

func _mk_round_btn(txt: String, bg: Color, border: Color, diam: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(diam, diam)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(diam / 2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45); sb.shadow_size = 8
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.18)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_font_size_override("font_size", 11)
	return b


func _build_proximity_loot_panel() -> void:
	_loot_panel = _mk_card(Color(0.05, 0.06, 0.09, 0.92), Color(0.98, 0.74, 0.20, 0.94), 14)
	_loot_panel.anchor_left = 1.0; _loot_panel.anchor_right = 1.0
	_loot_panel.anchor_top = 0.24; _loot_panel.anchor_bottom = 0.66
	_loot_panel.offset_left = -296; _loot_panel.offset_right = -14
	_loot_panel.offset_top = 0; _loot_panel.offset_bottom = 0
	_loot_panel.visible = false
	_root.add_child(_loot_panel)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 6)
	_loot_panel.add_child(main_v)

	# Header bar (Icon + Crate / Ground Title)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	main_v.add_child(hdr)

	_lbl_loot_title = Label.new()
	_lbl_loot_title.text = "📦 الغنائم القريبة"
	_lbl_loot_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_loot_title.add_theme_font_size_override("font_size", 13)
	_lbl_loot_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	hdr.add_child(_lbl_loot_title)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(0.98, 0.74, 0.20, 0.45)
	main_v.add_child(sep)

	# Scrollable PUBG-style Item Rows
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_v.add_child(sc)

	_loot_items_box = VBoxContainer.new()
	_loot_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loot_items_box.add_theme_constant_override("separation", 5)
	sc.add_child(_loot_items_box)

	# Footer: Take All [Q] + Quick Key Hint
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	main_v.add_child(foot)

	var b_all := _mk_btn("⚡ أخذ الكل (Q)", Color(0.86, 0.48, 0.06, 0.96), Color(1.0, 0.88, 0.36), func(): loot_take_all_pressed.emit())
	b_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(b_all)

	var hint_l := Label.new()
	hint_l.text = "[E] عنصر"
	hint_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_l.add_theme_font_size_override("font_size", 11)
	hint_l.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	foot.add_child(hint_l)

func update_proximity_loot(header_title: String, is_airdrop: bool, items: Array) -> void:
	if _loot_panel == null:
		return
	if items.is_empty() or _end_modal.visible or _full_map_panel.visible:
		if _loot_panel.visible:
			_loot_panel.visible = false
			_last_loot_sig = ""
		return

	# Build fast signature so we only rebuild buttons when contents change!
	var sig: String = header_title + "|" + ("1" if is_airdrop else "0")
	for it in items:
		var d: Dictionary = it as Dictionary
		sig += "|" + str(d.get("uid", ""))
	if sig == _last_loot_sig and _loot_panel.visible:
		return
	_last_loot_sig = sig

	_loot_panel.visible = true
	_lbl_loot_title.text = header_title

	# Highlight border red-gold for legendary AirDrops, warm gold for normal crates/loot
	var panel_sb := _loot_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb != null:
		panel_sb.border_color = Color(1.0, 0.28, 0.18, 0.98) if is_airdrop else Color(0.98, 0.74, 0.20, 0.94)

	for c in _loot_items_box.get_children():
		c.queue_free()

	for idx in range(items.size()):
		var d: Dictionary = items[idx] as Dictionary
		var uid: String = str(d.get("uid", ""))
		var icon: String = str(d.get("icon", "📦"))
		var nm: String = str(d.get("name", "عنصر"))
		var qty: String = str(d.get("qty", ""))
		var tier: String = str(d.get("tier", "common"))

		var bg_c: Color = Color(0.12, 0.14, 0.18, 0.94)
		var bd_c: Color = Color(0.45, 0.52, 0.62, 0.85)
		if tier == "legendary":
			bg_c = Color(0.32, 0.10, 0.08, 0.96)
			bd_c = Color(1.0, 0.42, 0.22, 0.98)
		elif tier == "rare":
			bg_c = Color(0.10, 0.20, 0.28, 0.95)
			bd_c = Color(0.38, 0.84, 1.0, 0.92)
		elif tier == "heal":
			bg_c = Color(0.08, 0.24, 0.14, 0.95)
			bd_c = Color(0.36, 0.96, 0.54, 0.92)

		var prefix: String = "[E] " if idx == 0 else ""
		var label_txt: String = "%s%s  %s   %s" % [prefix, icon, nm, qty]
		var btn := _mk_btn(label_txt, bg_c, bd_c, func(): loot_item_clicked.emit(uid))
		btn.custom_minimum_size = Vector2(0, 36)
		btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.add_theme_font_size_override("font_size", 12)
		_loot_items_box.add_child(btn)
