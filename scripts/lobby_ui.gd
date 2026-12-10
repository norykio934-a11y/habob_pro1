extends CanvasLayer
class_name LobbyUI

# ==================== HABOB PRO — AAA PUBG / FREE FIRE MAX LOBBY UI ====================
# - Carbon-obsidian frosted glass HUD with molten gold accents & drop shadows
# - Top-Left Profile Card with Rank Badge (Bronze -> Champion), Avatar Frame & Real XP Bar
# - Top-Right Gold/Diamond Capsules + Settings + Audio Mute + Logout
# - Clean Left Tactical Rail: Weapon Switch, Armory, Vault, Emotes, Daily Missions (+Gold!)
# - Bottom-Right Map Preview Card + Glowing Pulsing Gold START Button
# - Full Settings Modal with Graphics, Sensitivity, Audio, and Mobile Touch HUD Mode!

signal logout_requested()
signal quality_changed(quality: int)
signal music_volume_changed(vol: float)
signal start_match_requested(mode_id: String)

const SETTINGS_PATH: String = "user://habob_settings.cfg"

var _font: Font
var _firebase: FirebaseService
var _stage: Lobby3DStage
var _online: OnlineManager
var _profile: Dictionary = {}
var _modal_online: PanelContainer
var _lbl_onl_status: Label
var _lbl_onl_roster: Label
var _inp_join_code: LineEdit
var _inp_join_ip: LineEdit
var _btn_host_start: Button
var _rooms_box: VBoxContainer

var _lbl_name: Label
var _lbl_rank: Label
var _lbl_lvl: Label
var _bar_xp: ProgressBar
var _lbl_gold: Label
var _lbl_dia: Label
var _lbl_cloud: Label
var _lbl_mode_title: Label
var _lbl_mode_sub: Label
var _btn_start: Button
var _lbl_toast: Label
var _toast_card: PanelContainer
var _toast_t: float = 0.0
var _pulse_t: float = 0.0
var _music_muted: bool = false

var _modal_vault: PanelContainer
var _modal_weapons: PanelContainer
var _modal_missions: PanelContainer
var _modal_settings: PanelContainer
var _mission_claimed: Array[bool] = [false, false, false]

var _settings: Dictionary = {
	"quality": 1,
	"fps_cap": 60,
	"sens_general": 65.0,
	"sens_scope": 45.0,
	"music_vol": 0.75,
	"sfx_vol": 0.90,
	"touch_mode": 0 # 0=Auto (Mobile), 1=Always ON (Test on PC), 2=OFF
}

var _selected_mode: String = "br" # "br" or "training"

func setup(font: Font, fb: FirebaseService, stage: Lobby3DStage, onl: OnlineManager = null) -> void:
	layer = 10
	_font = font
	_firebase = fb
	_stage = stage
	_online = onl
	_load_settings()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	if _font != null:
		th.default_font = _font
	th.default_font_size = 14
	root.theme = th
	add_child(root)

	# 1. TOP-LEFT AAA PROFILE CARD (Avatar Badge + Name + Rank + Real XP Progress Bar)
	var prof_card := _mk_glass_card(Color(0.05, 0.06, 0.09, 0.88), Color(0.98, 0.74, 0.18, 0.92), 14)
	prof_card.position = Vector2(18, 16)
	prof_card.custom_minimum_size = Vector2(315, 86)
	root.add_child(prof_card)

	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	prof_card.add_child(ph)

	# Avatar Emblem Frame
	var av_box := _mk_glass_card(Color(0.18, 0.12, 0.05, 0.98), Color(1.0, 0.78, 0.22), 12)
	av_box.custom_minimum_size = Vector2(58, 58)
	var av_l := Label.new()
	av_l.text = "🦅"
	av_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_l.add_theme_font_size_override("font_size", 28)
	av_box.add_child(av_l)
	ph.add_child(av_box)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 3)
	ph.add_child(pv)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	pv.add_child(name_row)

	_lbl_name = Label.new()
	_lbl_name.text = "مقاتل هَبوب"
	_lbl_name.add_theme_font_size_override("font_size", 16)
	_lbl_name.add_theme_color_override("font_color", Color.WHITE)
	name_row.add_child(_lbl_name)

	_lbl_rank = Label.new()
	_lbl_rank.text = "🏅 برونزي I"
	_lbl_rank.add_theme_font_size_override("font_size", 11)
	_lbl_rank.add_theme_color_override("font_color", Color(1.0, 0.82, 0.30))
	name_row.add_child(_lbl_rank)

	_lbl_lvl = Label.new()
	_lbl_lvl.text = "Lv.1  •  XP 120 / 500"
	_lbl_lvl.add_theme_font_size_override("font_size", 11)
	_lbl_lvl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	pv.add_child(_lbl_lvl)

	_bar_xp = ProgressBar.new()
	_bar_xp.max_value = 500.0; _bar_xp.value = 120.0; _bar_xp.show_percentage = false
	_bar_xp.custom_minimum_size = Vector2(0, 7)
	var xp_bg := StyleBoxFlat.new(); xp_bg.bg_color = Color(0.14, 0.16, 0.22); xp_bg.set_corner_radius_all(4)
	var xp_fg := StyleBoxFlat.new(); xp_fg.bg_color = Color(1.0, 0.72, 0.16); xp_fg.set_corner_radius_all(4)
	_bar_xp.add_theme_stylebox_override("background", xp_bg)
	_bar_xp.add_theme_stylebox_override("fill", xp_fg)
	pv.add_child(_bar_xp)

	_lbl_cloud = Label.new()
	_lbl_cloud.text = "☁ متزامن مع Firebase"
	_lbl_cloud.add_theme_font_size_override("font_size", 10)
	_lbl_cloud.add_theme_color_override("font_color", Color(0.42, 0.96, 0.58))
	pv.add_child(_lbl_cloud)

	# 2. TOP-CENTER SEASON BANNER PILL
	var season_pill := _mk_glass_card(Color(0.06, 0.07, 0.10, 0.82), Color(0.98, 0.72, 0.20, 0.75), 14)
	season_pill.anchor_left = 0.5; season_pill.anchor_right = 0.5
	season_pill.offset_left = -140; season_pill.offset_right = 140
	season_pill.offset_top = 14; season_pill.offset_bottom = 48
	var slbl := Label.new()
	slbl.text = "🔥 الموسم 1 • عاصفة الهبوب 🔥"
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slbl.add_theme_font_size_override("font_size", 12)
	slbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	season_pill.add_child(slbl)
	root.add_child(season_pill)

	# 3. TOP-RIGHT CURRENCY CAPSULES & SYSTEM ICONS
	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0; top_right.anchor_right = 1.0
	top_right.offset_left = -490; top_right.offset_right = -18
	top_right.offset_top = 16; top_right.offset_bottom = 58
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	root.add_child(top_right)

	var gold_box := _mk_glass_card(Color(0.14, 0.11, 0.04, 0.90), Color(0.98, 0.78, 0.22, 0.90), 12)
	_lbl_gold = Label.new(); _lbl_gold.text = "🪙 1,500"
	_lbl_gold.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	gold_box.add_child(_lbl_gold); top_right.add_child(gold_box)

	var dia_box := _mk_glass_card(Color(0.05, 0.14, 0.22, 0.90), Color(0.35, 0.84, 1.0, 0.90), 12)
	_lbl_dia = Label.new(); _lbl_dia.text = "💎 50"
	_lbl_dia.add_theme_color_override("font_color", Color(0.48, 0.88, 1.0))
	dia_box.add_child(_lbl_dia); top_right.add_child(dia_box)

	var btn_mute := _mk_tac_btn("🔊", Color(0.12, 0.16, 0.22, 0.92), Color(0.55, 0.65, 0.78), func(): pass)
	btn_mute.custom_minimum_size = Vector2(44, 40)
	btn_mute.pressed.connect(func():
		_music_muted = not _music_muted
		btn_mute.text = "🔇" if _music_muted else "🔊"
		music_volume_changed.emit(0.0 if _music_muted else float(_settings.get("music_vol", 0.75)))
	)
	top_right.add_child(btn_mute)

	top_right.add_child(_mk_tac_btn("⚙ الإعدادات", Color(0.12, 0.18, 0.28, 0.94), Color(0.42, 0.78, 1.0), func(): _open_modal(_modal_settings)))
	top_right.add_child(_mk_tac_btn("خروج", Color(0.54, 0.12, 0.14, 0.94), Color(1.0, 0.42, 0.38), func(): logout_requested.emit()))

	# 4. LEFT TACTICAL MENU RAIL (Sleek Glass Buttons — Never Clutters Hero!)
	var left_rail := VBoxContainer.new()
	left_rail.position = Vector2(18, 120)
	left_rail.custom_minimum_size = Vector2(188, 280)
	left_rail.add_theme_constant_override("separation", 9)
	root.add_child(left_rail)

	left_rail.add_child(_mk_tac_btn("🌐  أونلاين • غرف اللعب", Color(0.08, 0.34, 0.24, 0.96), Color(0.32, 1.0, 0.62), open_online_modal))
	left_rail.add_child(_mk_tac_btn("🔫  تبديل السلاح باللوبي", Color(0.10, 0.22, 0.34, 0.90), Color(0.40, 0.82, 1.0), _on_cycle_weapon))
	left_rail.add_child(_mk_tac_btn("🎯  ترسانة الأسلحة", Color(0.12, 0.14, 0.18, 0.88), Color(0.96, 0.72, 0.22), func(): _open_modal(_modal_weapons)))
	left_rail.add_child(_mk_tac_btn("👕  المخزن والسكنات", Color(0.12, 0.14, 0.18, 0.88), Color(0.86, 0.62, 1.0), func(): _open_modal(_modal_vault)))
	left_rail.add_child(_mk_tac_btn("🏃  الحركات (Emotes)", Color(0.09, 0.26, 0.18, 0.90), Color(0.36, 0.94, 0.56), _on_cycle_anim))
	left_rail.add_child(_mk_tac_btn("🎁  مهام اليوم (+ذهب)", Color(0.28, 0.18, 0.06, 0.92), Color(1.0, 0.80, 0.24), func(): _open_modal(_modal_missions)))
	left_rail.add_child(_mk_tac_btn("📂  فحص الأصول 3D", Color(0.10, 0.11, 0.14, 0.84), Color(0.55, 0.60, 0.68), _show_assets_status))

	# Bottom-Left Subtle 360 Spin Hint
	var drag_pill := _mk_glass_card(Color(0.05, 0.06, 0.08, 0.72), Color(0.95, 0.76, 0.28, 0.55), 14)
	drag_pill.anchor_top = 1.0; drag_pill.anchor_bottom = 1.0
	drag_pill.offset_left = 18; drag_pill.offset_right = 330
	drag_pill.offset_top = -48; drag_pill.offset_bottom = -16
	var dh := Label.new()
	dh.text = "↔ اسحب في المنتصف لتدوير البطل 360°"
	dh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dh.add_theme_font_size_override("font_size", 12)
	dh.add_theme_color_override("font_color", Color(0.94, 0.90, 0.78))
	drag_pill.add_child(dh)
	root.add_child(drag_pill)

	# 5. BOTTOM-RIGHT AAA MAP SELECTOR CARD + GLOWING GOLD START BUTTON
	var br_box := VBoxContainer.new()
	br_box.anchor_left = 1.0; br_box.anchor_right = 1.0
	br_box.anchor_top = 1.0; br_box.anchor_bottom = 1.0
	br_box.offset_left = -345; br_box.offset_right = -20
	br_box.offset_top = -172; br_box.offset_bottom = -18
	br_box.add_theme_constant_override("separation", 10)
	root.add_child(br_box)

	var mode_card := _mk_glass_card(Color(0.06, 0.08, 0.12, 0.92), Color(0.96, 0.72, 0.22, 0.85), 14)
	mode_card.custom_minimum_size = Vector2(0, 74)
	var m_btn := Button.new()
	m_btn.flat = true
	m_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	m_btn.pressed.connect(_toggle_mode)
	mode_card.add_child(m_btn)

	var mv := VBoxContainer.new()
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_theme_constant_override("separation", 2)
	mode_card.add_child(mv)

	_lbl_mode_title = Label.new()
	_lbl_mode_title.text = "🗺  باتل رويال • غرب السودان (800m)"
	_lbl_mode_title.add_theme_font_size_override("font_size", 15)
	_lbl_mode_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
	mv.add_child(_lbl_mode_title)

	_lbl_mode_sub = Label.new()
	_lbl_mode_sub.text = "✈ طيارة + عربات + 21 مقاتل  •  اضغط لتغيير الطور ⇄"
	_lbl_mode_sub.add_theme_font_size_override("font_size", 11)
	_lbl_mode_sub.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
	mv.add_child(_lbl_mode_sub)
	br_box.add_child(mode_card)

	_btn_start = _mk_tac_btn("🔥  ابدأ المعركة  •  START", Color(0.92, 0.50, 0.04, 0.98), Color(1.0, 0.90, 0.42), func():
		start_match_requested.emit(_selected_mode)
	)
	_btn_start.custom_minimum_size = Vector2(0, 68)
	_btn_start.add_theme_font_size_override("font_size", 23)
	br_box.add_child(_btn_start)

	# Sleek Floating Toast Notification
	_toast_card = _mk_glass_card(Color(0.06, 0.08, 0.12, 0.94), Color(1.0, 0.78, 0.22, 0.95), 14)
	_toast_card.anchor_left = 0.24; _toast_card.anchor_right = 0.76
	_toast_card.offset_top = 60; _toast_card.offset_bottom = 104
	_toast_card.visible = false
	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 14)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.92, 0.46))
	_toast_card.add_child(_lbl_toast)
	root.add_child(_toast_card)

	_build_vault_modal(root)
	_build_weapons_modal(root)
	_build_missions_modal(root)
	_build_settings_modal(root)
	_build_online_modal(root)

func _toggle_mode() -> void:
	if _selected_mode == "br":
		_selected_mode = "online"
		_lbl_mode_title.text = "🌐  أونلاين • باتل رويال مع الأصدقاء"
		_lbl_mode_sub.text = "إنشاء غرفة بكود أو IP  •  اضغط لتغيير الطور ⇄"
	elif _selected_mode == "online":
		_selected_mode = "training"
		_lbl_mode_title.text = "🎯  ساحة التدريب القتالية"
		_lbl_mode_sub.text = "تجربة الكلاش والقناصة والـ Headshot  •  اضغط للتغيير ⇄"
	else:
		_selected_mode = "br"
		_lbl_mode_title.text = "🗺  باتل رويال • غرب السودان (800m)"
		_lbl_mode_sub.text = "✈ طيارة + عربات + 21 مقاتل  •  اضغط لتغيير الطور ⇄"

func set_profile(prof: Dictionary, is_cloud: bool) -> void:
	_profile = prof
	_lbl_name.text = str(prof.get("nickname", "مقاتل هَبوب"))
	var lvl: int = int(prof.get("level", 1))
	var xp: int = int(prof.get("xp", 120))
	var need: int = lvl * 500
	_lbl_lvl.text = "Lv.%d  •  XP %d / %d" % [lvl, xp, need]
	_bar_xp.max_value = float(need)
	_bar_xp.value = float(xp)
	_lbl_rank.text = _get_rank_badge(lvl)
	_lbl_gold.text = "🪙 %d" % int(prof.get("gold", 1500))
	_lbl_dia.text = "💎 %d" % int(prof.get("diamonds", 50))
	if is_cloud:
		_lbl_cloud.text = "☁ متزامن مع Firebase"
		_lbl_cloud.add_theme_color_override("font_color", Color(0.40, 0.96, 0.56))
	else:
		_lbl_cloud.text = "💾 محفوظ محلياً على الجهاز"
		_lbl_cloud.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))

func _get_rank_badge(lvl: int) -> String:
	if lvl >= 15: return "👑 بطل هَبوب"
	if lvl >= 10: return "💎 ماسي"
	if lvl >= 6:  return "🥇 ذهبي"
	if lvl >= 3:  return "🥈 فضي"
	return "🥉 برونزي"

func _on_cycle_weapon() -> void:
	var w_name: String = _stage.cycle_next_weapon()
	if w_name == "":
		_show_toast("ضع ملفات الأسلحة داخل assets_drop/weapons")
	else:
		_show_toast("🔫 السلاح في يد البطل: %s" % w_name)

func _on_cycle_anim() -> void:
	var next_a: String = _stage.cycle_next_animation()
	if next_a == "":
		_show_toast("لم يتم العثور على حركات في assets_drop")
	else:
		_show_toast("🏃 الحركة الحالية: %s (%d حركات جاهزة)" % [next_a, _stage.available_animations.size()])

func _show_assets_status() -> void:
	var msg: String = "البطل: %s  |  السلاح: %s  |  الحركات: %d" % [
		_stage.loaded_character_name,
		_stage.get_current_weapon_name(),
		_stage.available_animations.size()
	]
	_show_toast(msg)

func _build_vault_modal(root: Control) -> void:
	_modal_vault = _mk_modal_shell(root, "👕 المخزن والشخصيات (Vault)")
	var vb: VBoxContainer = _modal_vault.get_child(0) as VBoxContainer
	var skins: Array[Dictionary] = [
		{"id": "nomad_default", "name": "سكن 1: ابن القوز (Remy الأساسي)", "desc": "الشخصية المجهّزة بحركات Mixamo الكاملة"},
		{"id": "darfur_scout",  "name": "سكن 2: كشّاف جبل مرة",            "desc": "تمويه صحراوي خفيف للمناطق المفتوحة"},
		{"id": "kordofan_guard","name": "سكن 3: حارس التبلدي",              "desc": "درع تكتيكي ثقيل لمعارك القرب"}
	]
	for sk in skins:
		var sid: String = str(sk["id"])
		var sname: String = str(sk["name"])
		vb.add_child(_mk_tac_btn("%s — %s" % [sname, str(sk["desc"])], Color(0.12, 0.16, 0.22, 0.96), Color(0.82, 0.62, 1.0), func():
			_profile["equipped_skin"] = sid
			_firebase.save_profile_to_cloud(_profile)
			_show_toast("✔ تم تجهيز: " + sname)
		))

func _build_weapons_modal(root: Control) -> void:
	_modal_weapons = _mk_modal_shell(root, "🎯 ترسانة الأسلحة (Armory)")
	var vb: VBoxContainer = _modal_weapons.get_child(0) as VBoxContainer
	var wpns: Array[Dictionary] = [
		{"id": "akm",     "name": "كلاش AK-47",      "stats": "الضرر: 76%  •  مخزن 30  •  متوازن ومثالي"},
		{"id": "shotgun", "name": "شوتقن M870",      "stats": "الضرر: 94%  •  6 شظايا  •  فتّاك للمسافات القريبة"},
		{"id": "barrett", "name": "قناصة باريت .50", "stats": "الضرر: 100% •  سكوب 6x  •  قنص فوري للرأس"},
		{"id": "revolver","name": "ريفولفر .44",     "stats": "الضرر: 82%  •  دقة عالية  •  مسدس جانبي سريع"}
	]
	for w in wpns:
		var wid: String = str(w["id"])
		var wname: String = str(w["name"])
		vb.add_child(_mk_tac_btn("%s  |  %s" % [wname, str(w["stats"])], Color(0.14, 0.13, 0.11, 0.96), Color(0.98, 0.76, 0.22), func():
			_profile["equipped_weapon"] = wid
			_firebase.save_profile_to_cloud(_profile)
			_show_toast("✔ السلاح المفضل: " + wname)
		))

func _build_missions_modal(root: Control) -> void:
	_modal_missions = _mk_modal_shell(root, "🎁 مهام اليوم (Daily Missions)")
	var vb: VBoxContainer = _modal_missions.get_child(0) as VBoxContainer
	var missions: Array[Dictionary] = [
		{"title": "تسجيل الدخول اليومي للمعسكر", "reward": 250},
		{"title": "تجهيز سلاح في اللوبي وتجربة الحركة", "reward": 200},
		{"title": "مكافأة مقاتل الموسم الأول (عاصفة الهبوب)", "reward": 500}
	]
	for i in range(missions.size()):
		var m_idx: int = i
		var rew: int = int(missions[i]["reward"])
		var mb := _mk_tac_btn("🏆 %s  —  استلام 🪙 +%d ذهب" % [str(missions[i]["title"]), rew],
			Color(0.22, 0.16, 0.06, 0.96), Color(1.0, 0.80, 0.24), func(): pass)
		mb.pressed.connect(func():
			if _mission_claimed[m_idx]:
				_show_toast("تم استلام هذه المكافأة بالفعل اليوم!")
				return
			_mission_claimed[m_idx] = true
			mb.text = "✔ تم استلام 🪙 +%d ذهب" % rew
			mb.modulate = Color(0.65, 0.72, 0.65)
			_profile["gold"] = int(_profile.get("gold", 1500)) + rew
			_firebase.save_profile_to_cloud(_profile)
			set_profile(_profile, _firebase.is_cloud_connected)
			_show_toast("🪙 تمت إضافة +%d ذهب إلى حسابك!" % rew)
		)
		vb.add_child(mb)

func _build_settings_modal(root: Control) -> void:
	_modal_settings = _mk_modal_shell(root, "⚙ الإعدادات المتقدمة (جرافيك • حساسية • جويستيك الموبايل)")
	var vb: VBoxContainer = _modal_settings.get_child(0) as VBoxContainer

	# Graphics Quality
	var g_row := HBoxContainer.new(); g_row.add_theme_constant_override("separation", 8); vb.add_child(g_row)
	var gl := Label.new(); gl.text = "جودة الجرافيك:"; gl.custom_minimum_size = Vector2(165, 0); g_row.add_child(gl)
	var q_labels: Array[String] = ["خفيف (Redmi A3x)", "متوسط (سلس)", "فائق (Ultra)"]
	for qi in range(3):
		var q_idx: int = qi
		var qb := _mk_tac_btn(q_labels[qi], Color(0.12, 0.18, 0.26, 0.96), Color(0.44, 0.80, 1.0), func():
			_settings["quality"] = q_idx
			_save_settings()
			quality_changed.emit(q_idx)
			_show_toast("✔ تم ضبط الجرافيك: " + q_labels[q_idx])
		)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_row.add_child(qb)

	# Mobile Touch Joystick Control Setting (Auto / Always ON for PC preview / OFF)
	var t_row := HBoxContainer.new(); t_row.add_theme_constant_override("separation", 8); vb.add_child(t_row)
	var tl := Label.new(); tl.text = "جويستيك وأزرار اللمس:"; tl.custom_minimum_size = Vector2(165, 0); t_row.add_child(tl)
	var t_labels: Array[String] = ["تلقائي (للهاتف)", "تشغيل دائماً (معاينة)", "إيقاف (ماوس فقط)"]
	for ti in range(3):
		var t_idx: int = ti
		var tb := _mk_tac_btn(t_labels[ti], Color(0.14, 0.22, 0.16, 0.96), Color(0.42, 0.94, 0.56), func():
			_settings["touch_mode"] = t_idx
			_save_settings()
			_show_toast("📱 وضع اللمس: " + t_labels[t_idx])
		)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_row.add_child(tb)

	vb.add_child(_mk_slider_row("حساسية الكاميرا العامة:", "sens_general", 10.0, 100.0))
	vb.add_child(_mk_slider_row("حساسية سكوب القناصة:", "sens_scope", 10.0, 100.0))

	var m_row := HBoxContainer.new(); m_row.add_theme_constant_override("separation", 8); vb.add_child(m_row)
	var ml := Label.new(); ml.text = "صوت موسيقى اللوبي:"; ml.custom_minimum_size = Vector2(165, 0); m_row.add_child(ml)
	var m_sl := HSlider.new(); m_sl.min_value = 0.0; m_sl.max_value = 1.0; m_sl.step = 0.05
	m_sl.value = float(_settings.get("music_vol", 0.75))
	m_sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_sl.value_changed.connect(func(v: float):
		_settings["music_vol"] = v
		_save_settings()
		music_volume_changed.emit(v)
	)
	m_row.add_child(m_sl)

func _mk_slider_row(title_txt: String, key: String, min_v: float, max_v: float) -> HBoxContainer:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var lbl := Label.new(); lbl.text = title_txt; lbl.custom_minimum_size = Vector2(165, 0); row.add_child(lbl)
	var sl := HSlider.new(); sl.min_value = min_v; sl.max_value = max_v; sl.step = 1.0
	sl.value = float(_settings.get(key, 50.0))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(v: float):
		_settings[key] = v
		_save_settings()
	)
	row.add_child(sl)
	return row

func _mk_modal_shell(root: Control, title_txt: String) -> PanelContainer:
	var pc := _mk_glass_card(Color(0.05, 0.06, 0.09, 0.96), Color(0.98, 0.74, 0.20, 0.96), 18)
	pc.anchor_left = 0.16; pc.anchor_right = 0.84
	pc.anchor_top = 0.13; pc.anchor_bottom = 0.87
	pc.visible = false
	root.add_child(pc)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	pc.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new(); ttl.text = title_txt; ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 18); ttl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	hdr.add_child(ttl)
	hdr.add_child(_mk_tac_btn("إغلاق ✕", Color(0.60, 0.14, 0.16, 0.96), Color(1.0, 0.44, 0.40), func(): pc.visible = false))
	return pc

func open_online_modal() -> void:
	_open_modal(_modal_online)
	if _online != null:
		_online.refresh_public_rooms()

func _open_modal(target: PanelContainer) -> void:
	for m in [_modal_vault, _modal_weapons, _modal_missions, _modal_settings, _modal_online]:
		if m != null:
			m.visible = (m == target)

func show_toast_message(msg: String) -> void:
	_show_toast(msg)

func _show_toast(msg: String) -> void:
	_lbl_toast.text = msg
	_toast_card.visible = true
	_toast_t = 3.6

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast_card.visible = false
	# Subtle energetic pulse on the big gold START button
	if _btn_start != null:
		_pulse_t += delta * 2.8
		var glow: float = 0.94 + sin(_pulse_t) * 0.06
		_btn_start.modulate = Color(1.0, glow, glow * 0.96)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in _settings.keys():
			_settings[k] = cfg.get_value("habob", str(k), _settings[k])
	if _stage != null:
		_stage.apply_quality_preset(int(_settings.get("quality", 1)))
		_stage.set_music_volume_linear(float(_settings.get("music_vol", 0.75)))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in _settings.keys():
		cfg.set_value("habob", str(k), _settings[k])
	cfg.save(SETTINGS_PATH)

func _mk_glass_card(bg: Color, border: Color, rad: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.border_width_top = 2; sb.border_width_bottom = 2; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(rad); sb.set_content_margin_all(10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45); sb.shadow_size = 10
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _mk_tac_btn(txt: String, bg: Color, border: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(11); sb.set_content_margin_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35); sb.shadow_size = 6
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.16)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

func _build_online_modal(root: Control) -> void:
	_modal_online = _mk_modal_shell(root, "🌐  اللعب أونلاين • غرف هَبوب المباشرة")
	var vb: VBoxContainer = _modal_online.get_child(0) as VBoxContainer

	_lbl_onl_status = Label.new()
	_lbl_onl_status.text = "أنشئ غرفة جديدة وشارك الكود (أو الـ IP على نفس الشبكة/الهوتسبوت) مع أصدقائك!"
	_lbl_onl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_onl_status.add_theme_font_size_override("font_size", 13)
	_lbl_onl_status.add_theme_color_override("font_color", Color(0.50, 0.96, 0.72))
	vb.add_child(_lbl_onl_status)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	vb.add_child(host_row)

	var btn_host := _mk_tac_btn("👑 إنشاء غرفة أونلاين", Color(0.10, 0.42, 0.24), Color(0.38, 1.0, 0.62), func():
		if _online != null:
			_online.host_room(str(_profile.get("nickname", "قائد الغرفة")))
	)
	btn_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_row.add_child(btn_host)

	host_row.add_child(_mk_tac_btn("🔄 تحديث الغرف", Color(0.12, 0.22, 0.34), Color(0.42, 0.80, 1.0), func():
		if _online != null:
			_online.refresh_public_rooms()
	))

	host_row.add_child(_mk_tac_btn("🚪 مغادرة", Color(0.45, 0.12, 0.14), Color(1.0, 0.42, 0.42), func():
		if _online != null:
			_online.leave_room()
			_lbl_onl_status.text = "تمت مغادرة الغرفة."
			_btn_host_start.visible = false
	))

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	vb.add_child(code_row)

	_inp_join_code = LineEdit.new()
	_inp_join_code.placeholder_text = "كود الغرفة (4 أرقام، مثال: 4829)"
	_inp_join_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_inp_join_code)

	code_row.add_child(_mk_tac_btn("🔑 انضمام بالكود", Color(0.86, 0.54, 0.08), Color(1.0, 0.88, 0.38), func():
		if _online != null:
			_online.join_room_code(_inp_join_code.text, str(_profile.get("nickname", "مقاتل")))
	))

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	vb.add_child(ip_row)

	_inp_join_ip = LineEdit.new()
	_inp_join_ip.placeholder_text = "أو أدخل IP المضيف مباشرة (مثال: 192.168.1.5)"
	_inp_join_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_inp_join_ip)

	ip_row.add_child(_mk_tac_btn("📡 اتصال بـ IP", Color(0.16, 0.24, 0.38), Color(0.48, 0.82, 1.0), func():
		if _online != null:
			_online.join_room_ip(_inp_join_ip.text, str(_profile.get("nickname", "مقاتل")))
	))

	var ros_card := _mk_glass_card(Color(0.08, 0.10, 0.15, 0.94), Color(0.95, 0.74, 0.24, 0.60), 10)
	_lbl_onl_roster = Label.new()
	_lbl_onl_roster.text = "اللاعبون في الغرفة (0): لم تنضم لغرفة بعد."
	_lbl_onl_roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_onl_roster.add_theme_font_size_override("font_size", 12)
	_lbl_onl_roster.add_theme_color_override("font_color", Color(1.0, 0.92, 0.60))
	ros_card.add_child(_lbl_onl_roster)
	vb.add_child(ros_card)

	_btn_host_start = _mk_tac_btn("🔥  ابدأ المعركة الأونلاين للجميع الآن!", Color(0.94, 0.48, 0.04), Color(1.0, 0.92, 0.46), func():
		if _online != null and _online.is_host:
			_modal_online.visible = false
			_online.host_launch_match()
	)
	_btn_host_start.custom_minimum_size = Vector2(0, 48)
	_btn_host_start.visible = false
	vb.add_child(_btn_host_start)

	var pub_lbl := Label.new()
	pub_lbl.text = "🌍 الغرف المتاحة الآن على السيرفر:"
	pub_lbl.add_theme_font_size_override("font_size", 12)
	pub_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
	vb.add_child(pub_lbl)

	_rooms_box = VBoxContainer.new()
	_rooms_box.add_theme_constant_override("separation", 6)
	vb.add_child(_rooms_box)

	if _online != null:
		_online.room_status_changed.connect(func(msg: String, ok: bool):
			_lbl_onl_status.text = msg
			_lbl_onl_status.add_theme_color_override("font_color", Color(0.38, 1.0, 0.62) if ok else Color(1.0, 0.78, 0.34))
			_btn_host_start.visible = (_online.is_online_active and _online.is_host)
			_show_toast(msg)
		)
		_online.players_list_updated.connect(func(plist: Dictionary):
			if plist.is_empty():
				_lbl_onl_roster.text = "اللاعبون في الغرفة (0): لم تنضم لغرفة بعد."
			else:
				var names: Array[String] = []
				for pid in plist.keys():
					var pinfo: Dictionary = plist[pid] as Dictionary
					var tag: String = " 👑" if int(pid) == 1 else ""
					names.append(str(pinfo.get("name", "لاعب")) + tag)
				_lbl_onl_roster.text = "اللاعبون في الغرفة (%d):  %s" % [names.size(), "  •  ".join(names)]
			_btn_host_start.visible = (_online.is_online_active and _online.is_host)
		)
		_online.public_rooms_updated.connect(_render_public_rooms)

func _render_public_rooms(rooms: Array) -> void:
	for c in _rooms_box.get_children():
		c.queue_free()
	if rooms.is_empty():
		var el := Label.new()
		el.text = "لا توجد غرف نشطة حالياً — اضغط «إنشاء غرفة أونلاين» لتكون الأول!"
		el.add_theme_font_size_override("font_size", 11)
		el.add_theme_color_override("font_color", Color(0.66, 0.72, 0.80))
		_rooms_box.add_child(el)
		return
	for i in range(mini(4, rooms.size())):
		var r: Dictionary = rooms[i] as Dictionary
		var r_ip: String = str(r.get("ip", ""))
		var r_port: int = int(r.get("port", 7777))
		var r_code: String = str(r.get("code", "----"))
		var r_host: String = str(r.get("host", "قائد"))
		var r_cnt: int = int(r.get("count", 1))
		var btn := _mk_tac_btn(
			"غرفة #%s  •  القائد: %s  •  لاعبين: %d  ➔  انضمام" % [r_code, r_host, r_cnt],
			Color(0.10, 0.15, 0.22, 0.94), Color(0.40, 0.84, 1.0),
			func():
				if _online != null:
					_online.join_room_ip(r_ip, str(_profile.get("nickname", "مقاتل")), r_port)
		)
		_rooms_box.add_child(btn)
