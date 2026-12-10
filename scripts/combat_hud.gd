extends CanvasLayer
class_name CombatHUD

# ==================== FREE FIRE / PUBG COMBAT HUD (4 WEAPONS + TPP CAMERA TOGGLE) ====================

signal weapon_slot_selected(slot_idx: int)
signal fire_state_changed(held: bool)
signal ads_toggled()
signal reload_pressed()
signal sprint_toggled()
signal camera_mode_toggled()
signal back_to_lobby_pressed()

var _font: Font
var _root: Control
var _crosshair: Control
var _scope_overlay: Control
var _dmg_layer: Control

var _lbl_ammo: Label
var _lbl_weapon: Label
var _lbl_kills: Label
var _lbl_toast: Label
var _lbl_hint: Label
var _slot_btns: Array[Button] = []

var _hit_t: float = 0.0
var _hit_is_head: bool = false
var _toast_t: float = 0.0
var _is_ads: bool = false
var _is_sniper_scope: bool = false
var _kills: int = 0

var _floating_nums: Array[Dictionary] = []

func setup(font: Font) -> void:
	layer = 12
	_font = font

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	if _font != null:
		th.default_font = _font
	th.default_font_size = 14
	_root.theme = th
	add_child(_root)

	_dmg_layer = Control.new()
	_dmg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dmg_layer)

	_scope_overlay = Control.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.visible = false
	_scope_overlay.draw.connect(_draw_scope)
	_root.add_child(_scope_overlay)

	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)

	# Top-Left: Back to Lobby + Kills + Camera Perspective Switch
	var top_left := HBoxContainer.new()
	top_left.position = Vector2(16, 14)
	top_left.add_theme_constant_override("separation", 8)
	_root.add_child(top_left)

	top_left.add_child(_mk_btn("⬅ العودة للوبي", Color(0.62, 0.16, 0.16, 0.94), func(): back_to_lobby_pressed.emit()))
	top_left.add_child(_mk_btn("👁 منظور (V)", Color(0.18, 0.30, 0.48, 0.92), func(): camera_mode_toggled.emit()))

	var kill_card := _mk_card(Color(0.08, 0.08, 0.10, 0.88), Color(0.98, 0.78, 0.24, 0.90))
	_lbl_kills = Label.new()
	_lbl_kills.text = "🎯 القتلى: 0"
	_lbl_kills.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	kill_card.add_child(_lbl_kills)
	top_left.add_child(kill_card)

	# Top-Right Controls Hint
	var hint_card := _mk_card(Color(0.06, 0.07, 0.10, 0.84), Color(0.55, 0.62, 0.72, 0.70))
	hint_card.anchor_left = 1.0; hint_card.anchor_right = 1.0
	hint_card.offset_left = -450; hint_card.offset_right = -16
	hint_card.offset_top = 14; hint_card.offset_bottom = 50
	_lbl_hint = Label.new()
	_lbl_hint.text = "WASD حركة • ماوس تصويب • 1-4 أسلحة • كليك يمين سكوب • V منظور • ESC ماوس"
	_lbl_hint.add_theme_font_size_override("font_size", 11)
	_lbl_hint.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95))
	hint_card.add_child(_lbl_hint)
	_root.add_child(hint_card)

	# Center Toast
	_lbl_toast = Label.new()
	_lbl_toast.anchor_left = 0.25; _lbl_toast.anchor_right = 0.75
	_lbl_toast.offset_top = 66; _lbl_toast.offset_bottom = 104
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 18)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.92, 0.40))
	_lbl_toast.visible = false
	_root.add_child(_lbl_toast)

	# Bottom-Center 4 Weapon Slots & Ammo
	var bot_box := VBoxContainer.new()
	bot_box.anchor_left = 0.5; bot_box.anchor_right = 0.5
	bot_box.anchor_top = 1.0; bot_box.anchor_bottom = 1.0
	bot_box.offset_left = -290; bot_box.offset_right = 290
	bot_box.offset_top = -104; bot_box.offset_bottom = -12
	bot_box.add_theme_constant_override("separation", 6)
	_root.add_child(bot_box)

	var ammo_row := HBoxContainer.new()
	ammo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo_row.add_theme_constant_override("separation", 14)
	bot_box.add_child(ammo_row)

	_lbl_weapon = Label.new()
	_lbl_weapon.text = "كلاش AK-47"
	_lbl_weapon.add_theme_font_size_override("font_size", 15)
	_lbl_weapon.add_theme_color_override("font_color", Color.WHITE)
	ammo_row.add_child(_lbl_weapon)

	_lbl_ammo = Label.new()
	_lbl_ammo.text = "30 / 150"
	_lbl_ammo.add_theme_font_size_override("font_size", 18)
	_lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	ammo_row.add_child(_lbl_ammo)

	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	bot_box.add_child(slots_row)

	var slot_names: Array[String] = ["[1] كلاش AK-47", "[2] شوتقن M870", "[3] قناصة باريت", "[4] ريفولفر .44"]
	for i in range(4):
		var s_idx: int = i
		var sb := _mk_btn(slot_names[i], Color(0.14, 0.17, 0.22, 0.92), func(): weapon_slot_selected.emit(s_idx))
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots_row.add_child(sb)
		_slot_btns.append(sb)

	# Bottom-Right Action Buttons
	var act_grid := GridContainer.new()
	act_grid.columns = 2
	act_grid.anchor_left = 1.0; act_grid.anchor_right = 1.0
	act_grid.anchor_top = 1.0; act_grid.anchor_bottom = 1.0
	act_grid.offset_left = -225; act_grid.offset_right = -16
	act_grid.offset_top = -155; act_grid.offset_bottom = -16
	act_grid.add_theme_constant_override("h_separation", 8)
	act_grid.add_theme_constant_override("v_separation", 8)
	_root.add_child(act_grid)

	var btn_fire := _mk_btn("🔥 إطلاق نار", Color(0.84, 0.22, 0.14, 0.95), func(): pass)
	btn_fire.custom_minimum_size = Vector2(100, 56)
	btn_fire.button_down.connect(func(): fire_state_changed.emit(true))
	btn_fire.button_up.connect(func(): fire_state_changed.emit(false))
	act_grid.add_child(btn_fire)

	var btn_ads := _mk_btn("🎯 سكوب", Color(0.16, 0.34, 0.56, 0.95), func(): ads_toggled.emit())
	btn_ads.custom_minimum_size = Vector2(96, 56)
	act_grid.add_child(btn_ads)

	var btn_rel := _mk_btn("🔄 تعمير (R)", Color(0.20, 0.42, 0.24, 0.95), func(): reload_pressed.emit())
	btn_rel.custom_minimum_size = Vector2(100, 48)
	act_grid.add_child(btn_rel)

	var btn_spr := _mk_btn("🏃 جري", Color(0.42, 0.32, 0.12, 0.95), func(): sprint_toggled.emit())
	btn_spr.custom_minimum_size = Vector2(96, 48)
	act_grid.add_child(btn_spr)

func update_weapon_ui(w_name: String, mag: int, reserve: int, active_idx: int, is_reloading: bool) -> void:
	_lbl_weapon.text = w_name
	_lbl_ammo.text = "جاري التعمير..." if is_reloading else ("%d / %d" % [mag, reserve])
	for i in range(_slot_btns.size()):
		_slot_btns[i].modulate = Color(1.0, 0.92, 0.35) if i == active_idx else Color(0.76, 0.80, 0.86)

func set_aim_state(ads: bool, sniper_scope: bool) -> void:
	_is_ads = ads
	_is_sniper_scope = sniper_scope
	_scope_overlay.visible = sniper_scope
	_scope_overlay.queue_redraw()
	_crosshair.queue_redraw()

func show_hit(screen_pos: Vector2, dmg: int, is_head: bool, killed: bool) -> void:
	_hit_t = 0.22
	_hit_is_head = is_head
	_crosshair.queue_redraw()

	var lbl := Label.new()
	lbl.text = ("💀 -%d HEADSHOT!" % dmg) if is_head else ("-%d" % dmg)
	lbl.add_theme_font_size_override("font_size", 24 if is_head else 18)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.20, 0.18) if is_head else Color(1.0, 0.96, 0.82))
	lbl.position = screen_pos + Vector2(randf_range(-18.0, 18.0), -20.0)
	_dmg_layer.add_child(lbl)
	_floating_nums.append({"node": lbl, "t": 0.85})

	if killed:
		_kills += 1
		_lbl_kills.text = "🎯 القتلى: %d" % _kills
		show_toast("🔥 تم القضاء على الهدف! (إصابة رأس)" if is_head else "✔ تم القضاء على الهدف!")

func show_toast(msg: String) -> void:
	_lbl_toast.text = msg
	_lbl_toast.visible = true
	_toast_t = 2.6

func _process(delta: float) -> void:
	if _hit_t > 0.0:
		_hit_t -= delta
		_crosshair.queue_redraw()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_lbl_toast.visible = false
	for i in range(_floating_nums.size() - 1, -1, -1):
		var d: Dictionary = _floating_nums[i]
		var lbl: Label = d["node"] as Label
		var t: float = float(d["t"]) - delta
		d["t"] = t
		if is_instance_valid(lbl):
			lbl.position.y -= delta * 58.0
			lbl.modulate.a = clampf(t / 0.85, 0.0, 1.0)
		if t <= 0.0:
			if is_instance_valid(lbl):
				lbl.queue_free()
			_floating_nums.remove_at(i)

func _draw_crosshair() -> void:
	if _is_sniper_scope:
		return
	var c: Vector2 = _crosshair.size * 0.5
	var gap: float = 4.0 if _is_ads else 9.0
	var ln: float = 10.0
	var col: Color = Color(1.0, 0.22, 0.18) if (_hit_t > 0.0 and _hit_is_head) else (Color(1.0, 0.92, 0.30) if _hit_t > 0.0 else Color(1.0, 1.0, 1.0, 0.90))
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

func _mk_card(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(10); sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _mk_btn(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = Color(0.98, 0.78, 0.24, 0.88)
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(10); sb.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.18)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b
