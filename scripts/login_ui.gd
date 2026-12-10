extends CanvasLayer
class_name LoginUI

# ==================== HABOB PRO — FREE FIRE STYLE KEY-ART LOGIN SCREEN ====================
# Pure full-screen game key-art wallpaper (zero 3D player on entry!), subtle cinematic zoom,
# animated floating embers, top status bar, and sleek bottom sign-in icons (Google / Email / Guest).

var _font: Font
var _firebase: FirebaseService
var _is_signup: bool = false

var _bg_tex_rect: TextureRect
var _ember_canvas: Control
var _embers: Array[Dictionary] = []
var _anim_t: float = 0.0

var _lbl_status_bar: Label
var _btn_tap_start: Button

var _dim_overlay: ColorRect
var _modal_google: PanelContainer
var _modal_email: PanelContainer

var _inp_g_email: LineEdit
var _inp_g_nick: LineEdit
var _lbl_g_status: Label

var _btn_tab_in: Button
var _btn_tab_up: Button
var _row_nick: VBoxContainer
var _inp_nick: LineEdit
var _inp_email: LineEdit
var _inp_pass: LineEdit
var _btn_submit: Button
var _lbl_e_status: Label

func setup(font: Font, fb: FirebaseService) -> void:
	_font = font
	_firebase = fb
	layer = 20

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	if _font != null:
		th.default_font = _font
	th.default_font_size = 14
	root.theme = th
	add_child(root)

	# 1. Fullscreen Key-Art Wallpaper
	var bg_clip := Control.new()
	bg_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_clip.clip_contents = true
	root.add_child(bg_clip)

	_bg_tex_rect = TextureRect.new()
	_bg_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex_rect.texture = _load_splash_texture()
	_bg_tex_rect.pivot_offset = Vector2(640.0, 360.0)
	bg_clip.add_child(_bg_tex_rect)

	var top_grad := ColorRect.new()
	top_grad.anchor_left = 0.0; top_grad.anchor_right = 1.0
	top_grad.anchor_top = 0.0; top_grad.anchor_bottom = 0.0
	top_grad.offset_bottom = 86.0
	top_grad.color = Color(0.03, 0.04, 0.06, 0.56)
	top_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_grad)

	var bot_grad := ColorRect.new()
	bot_grad.anchor_left = 0.0; bot_grad.anchor_right = 1.0
	bot_grad.anchor_top = 1.0; bot_grad.anchor_bottom = 1.0
	bot_grad.offset_top = -215.0
	bot_grad.color = Color(0.03, 0.035, 0.055, 0.80)
	bot_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bot_grad)

	# 2. Animated Desert Embers Overlay
	_ember_canvas = Control.new()
	_ember_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ember_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ember_canvas.draw.connect(_draw_embers)
	root.add_child(_ember_canvas)
	for _i in range(42):
		_embers.append({
			"x": randf(), "y": randf(),
			"vx": randf_range(-0.015, 0.028),
			"vy": randf_range(-0.045, -0.014),
			"r": randf_range(1.4, 3.6),
			"a": randf_range(0.35, 0.92)
		})

	# 3. Top Header Bar
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.0; top_bar.anchor_right = 1.0
	top_bar.offset_left = 24; top_bar.offset_right = -24
	top_bar.offset_top = 16; top_bar.offset_bottom = 56
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)

	top_bar.add_child(_mk_pill("  HABOB PRO v5.0 • السيزون الأول  ", Color(0.06, 0.08, 0.12, 0.82), Color(1.0, 0.80, 0.24)))
	var spacer_top := Control.new()
	spacer_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer_top)

	var srv_txt: String = "  ● خوادم Firebase أونلاين متصل  " if FirebaseConfig.is_configured() else "  ● الوضع المحلي جاهز  "
	var srv_col: Color = Color(0.28, 0.96, 0.56) if FirebaseConfig.is_configured() else Color(1.0, 0.82, 0.32)
	top_bar.add_child(_mk_pill(srv_txt, Color(0.06, 0.08, 0.12, 0.82), srv_col))

	# 4. Top-Left Title Emblem
	var logo_box := VBoxContainer.new()
	logo_box.anchor_left = 0.0; logo_box.anchor_top = 0.0
	logo_box.offset_left = 30; logo_box.offset_top = 68
	logo_box.offset_right = 520; logo_box.offset_bottom = 175
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(logo_box)

	var lbl_title := Label.new()
	lbl_title.text = "هَـبـوب • HABOB PRO"
	lbl_title.add_theme_font_size_override("font_size", 42)
	lbl_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.24))
	lbl_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	lbl_title.add_theme_constant_override("shadow_offset_x", 3)
	lbl_title.add_theme_constant_override("shadow_offset_y", 3)
	logo_box.add_child(lbl_title)

	var lbl_sub := Label.new()
	lbl_sub.text = "معركة البقاء الملكية • غرب السودان  •  أونلاين + بوتات"
	lbl_sub.add_theme_font_size_override("font_size", 15)
	lbl_sub.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
	lbl_sub.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl_sub.add_theme_constant_override("shadow_offset_x", 2)
	lbl_sub.add_theme_constant_override("shadow_offset_y", 2)
	logo_box.add_child(lbl_sub)

	# 5. Bottom Free Fire Action Dock
	var dock_v := VBoxContainer.new()
	dock_v.anchor_left = 0.5; dock_v.anchor_right = 0.5
	dock_v.anchor_top = 1.0; dock_v.anchor_bottom = 1.0
	dock_v.offset_left = -360; dock_v.offset_right = 360
	dock_v.offset_top = -196; dock_v.offset_bottom = -18
	dock_v.alignment = BoxContainer.ALIGNMENT_END
	dock_v.add_theme_constant_override("separation", 12)
	root.add_child(dock_v)

	_lbl_status_bar = Label.new()
	_lbl_status_bar.text = ""
	_lbl_status_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status_bar.add_theme_font_size_override("font_size", 13)
	_lbl_status_bar.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	dock_v.add_child(_lbl_status_bar)

	if _firebase.has_saved_session():
		var saved: Dictionary = _firebase.get_saved_profile_preview()
		var sname: String = str(saved.get("nickname", "مقاتل هَبوب"))
		var slvl: int = int(saved.get("level", 1))
		_btn_tap_start = _mk_btn(
			"▶   اضغط للبدء • TAP TO START   (%s • Lv.%d)" % [sname, slvl],
			Color(0.96, 0.62, 0.08, 0.96), Color(1.0, 0.92, 0.52),
			func(): _firebase.resume_saved_session(), 52, 18
		)
		_btn_tap_start.add_theme_color_override("font_color", Color(0.06, 0.05, 0.04))
		dock_v.add_child(_btn_tap_start)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 14)
	dock_v.add_child(icon_row)

	var btn_google := _mk_google_btn(func(): _open_popup(_modal_google))
	icon_row.add_child(btn_google)

	var btn_email := _mk_btn(
		"✉   حساب إلكتروني",
		Color(0.11, 0.14, 0.22, 0.94), Color(1.0, 0.76, 0.22),
		func(): _open_popup(_modal_email), 48, 15
	)
	btn_email.custom_minimum_size = Vector2(195, 48)
	icon_row.add_child(btn_email)

	var btn_guest := _mk_btn(
		"👤   دخول كضيف",
		Color(0.10, 0.12, 0.16, 0.92), Color(0.55, 0.62, 0.74),
		func(): _firebase.login_as_guest(""), 48, 15
	)
	btn_guest.custom_minimum_size = Vector2(165, 48)
	icon_row.add_child(btn_guest)

	var lbl_foot := Label.new()
	lbl_foot.text = "HABOB PRO STUDIO • غرب السودان  |  يُحفظ تقدمك تلقائياً على سحابة Firebase"
	lbl_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_foot.add_theme_font_size_override("font_size", 11)
	lbl_foot.add_theme_color_override("font_color", Color(0.70, 0.74, 0.80, 0.85))
	dock_v.add_child(lbl_foot)

	# 6. Modal Dim Backdrop & Popups
	_dim_overlay = ColorRect.new()
	_dim_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_overlay.color = Color(0.02, 0.03, 0.05, 0.72)
	_dim_overlay.visible = false
	root.add_child(_dim_overlay)

	_build_google_modal(root)
	_build_email_modal(root)

	_firebase.auth_failed.connect(_on_auth_failed)

func _load_splash_texture() -> Texture2D:
	var direct_paths: Array[String] = [
		"res://assets_drop/login_bg.jpg",
		"res://assets_drop/login_bg.jpeg",
		"res://assets_drop/login_bg.png",
		"res://textures/login_bg.jpg",
		"res://textures/login_bg.png"
	]
	for p in direct_paths:
		if ResourceLoader.exists(p):
			var r: Resource = load(p)
			if r is Texture2D:
				return r as Texture2D
		var abs_p: String = ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				return ImageTexture.create_from_image(img)
	return null

func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	if _bg_tex_rect != null:
		var vp: Vector2 = _bg_tex_rect.size
		if vp.x > 10.0:
			_bg_tex_rect.pivot_offset = vp * 0.5
		var s: float = 1.04 + sin(_anim_t * 0.28) * 0.035
		_bg_tex_rect.scale = Vector2(s, s)
	if _btn_tap_start != null:
		var pulse: float = 0.88 + 0.12 * sin(_anim_t * 4.2)
		_btn_tap_start.modulate = Color(1.0, pulse, 0.82 + 0.18 * pulse, 1.0)
	for e in _embers:
		e["x"] = fposmod(float(e["x"]) + float(e["vx"]) * delta, 1.0)
		e["y"] = float(e["y"]) + float(e["vy"]) * delta
		if float(e["y"]) < -0.02:
			e["y"] = 1.04
			e["x"] = randf()
	if _ember_canvas != null:
		_ember_canvas.queue_redraw()

func _draw_embers() -> void:
	var s: Vector2 = _ember_canvas.size
	for e in _embers:
		var p := Vector2(float(e["x"]) * s.x, float(e["y"]) * s.y)
		var rad: float = float(e["r"])
		var a: float = float(e["a"]) * (0.65 + 0.35 * sin(_anim_t * 3.5 + p.x * 0.05))
		_ember_canvas.draw_circle(p, rad * 2.0, Color(1.0, 0.55, 0.12, a * 0.25))
		_ember_canvas.draw_circle(p, rad, Color(1.0, 0.86, 0.38, a))

func _build_google_modal(root: Control) -> void:
	_modal_google = _mk_popup_shell(root, "G   تسجيل الدخول عبر حساب Google", 460, 325)
	var vb: VBoxContainer = _modal_google.get_node("Body") as VBoxContainer

	var hint := Label.new()
	hint.text = "اربط بريد Gmail الخاص بك لحفظ رتبتك وذهبك واللعب أونلاين مع أصدقائك:"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	vb.add_child(hint)

	_inp_g_email = _mk_input("بريد Gmail (مثال: ahmed@gmail.com)")
	vb.add_child(_inp_g_email)

	_inp_g_nick = _mk_input("اسمك داخل المعركة (اختياري)")
	vb.add_child(_inp_g_nick)

	var btn_go := _mk_btn(
		"G   متابعة بحساب Google",
		Color(0.97, 0.98, 1.0), Color(0.26, 0.52, 0.96),
		func():
			_lbl_g_status.text = "⏳ جاري ربط حساب Google مع سحابة هَبوب..."
			_firebase.sign_in_with_google_account(_inp_g_email.text, _inp_g_nick.text),
		46, 15
	)
	btn_go.add_theme_color_override("font_color", Color(0.10, 0.12, 0.16))
	vb.add_child(btn_go)

	_lbl_g_status = Label.new()
	_lbl_g_status.text = ""
	_lbl_g_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_g_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_g_status.add_theme_font_size_override("font_size", 12)
	_lbl_g_status.add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
	vb.add_child(_lbl_g_status)

func _build_email_modal(root: Control) -> void:
	_modal_email = _mk_popup_shell(root, "✉   حساب هَبوب الإلكتروني (Firebase)", 460, 405)
	var vb: VBoxContainer = _modal_email.get_node("Body") as VBoxContainer

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)

	_btn_tab_in = _mk_btn("تسجيل الدخول", Color(0.92, 0.62, 0.10), Color(1.0, 0.85, 0.35), func(): _set_email_mode(false), 38, 13)
	_btn_tab_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(_btn_tab_in)

	_btn_tab_up = _mk_btn("إنشاء حساب جديد", Color(0.12, 0.14, 0.20), Color(0.32, 0.36, 0.46), func(): _set_email_mode(true), 38, 13)
	_btn_tab_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(_btn_tab_up)

	_row_nick = VBoxContainer.new()
	_row_nick.visible = false
	vb.add_child(_row_nick)
	_inp_nick = _mk_input("الاسم في المعركة (مثال: صقر الخرطوم)")
	_row_nick.add_child(_inp_nick)

	_inp_email = _mk_input("البريد الإلكتروني (name@email.com)")
	vb.add_child(_inp_email)

	_inp_pass = _mk_input("كلمة المرور (6 أحرف فأكثر)")
	_inp_pass.secret = true
	vb.add_child(_inp_pass)

	_btn_submit = _mk_btn("دخول إلى ساحة المعركة  ➔", Color(0.92, 0.62, 0.10), Color(1.0, 0.88, 0.42), _on_email_submit, 46, 15)
	_btn_submit.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08))
	vb.add_child(_btn_submit)

	_lbl_e_status = Label.new()
	_lbl_e_status.text = ""
	_lbl_e_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_e_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_e_status.add_theme_font_size_override("font_size", 12)
	_lbl_e_status.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	vb.add_child(_lbl_e_status)

func _set_email_mode(signup: bool) -> void:
	_is_signup = signup
	_row_nick.visible = signup
	_btn_submit.text = "إنشاء الحساب والدخول  ➔" if signup else "دخول إلى ساحة المعركة  ➔"
	_apply_btn_style(_btn_tab_in, Color(0.12, 0.14, 0.20) if signup else Color(0.92, 0.62, 0.10), Color(1.0, 0.84, 0.34))
	_apply_btn_style(_btn_tab_up, Color(0.92, 0.62, 0.10) if signup else Color(0.12, 0.14, 0.20), Color(1.0, 0.84, 0.34))

func _on_email_submit() -> void:
	_lbl_e_status.text = "⏳ جاري التحقق من الحساب..."
	if _is_signup:
		_firebase.sign_up_email(_inp_email.text, _inp_pass.text, _inp_nick.text)
	else:
		_firebase.sign_in_email(_inp_email.text, _inp_pass.text)

func _on_auth_failed(msg: String) -> void:
	_lbl_status_bar.text = "⚠️ " + msg
	if _lbl_g_status != null: _lbl_g_status.text = msg
	if _lbl_e_status != null: _lbl_e_status.text = msg

func _open_popup(modal: PanelContainer) -> void:
	_modal_google.visible = false
	_modal_email.visible = false
	_dim_overlay.visible = true
	modal.visible = true

func _close_popups() -> void:
	_dim_overlay.visible = false
	_modal_google.visible = false
	_modal_email.visible = false

func _mk_popup_shell(root: Control, title_txt: String, w: int, h: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.anchor_left = 0.5; p.anchor_right = 0.5
	p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.offset_left = -w * 0.5; p.offset_right = w * 0.5
	p.offset_top = -h * 0.5; p.offset_bottom = h * 0.5
	p.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.08, 0.12, 0.96)
	st.border_color = Color(1.0, 0.76, 0.22, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(16)
	st.content_margin_left = 22; st.content_margin_right = 22
	st.content_margin_top = 18; st.content_margin_bottom = 18
	st.shadow_size = 24; st.shadow_color = Color(0.0, 0.0, 0.0, 0.78)
	p.add_theme_stylebox_override("panel", st)
	root.add_child(p)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 12)
	p.add_child(body)

	var hdr := HBoxContainer.new()
	body.add_child(hdr)

	var tl := Label.new()
	tl.text = title_txt
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_theme_font_size_override("font_size", 17)
	tl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	hdr.add_child(tl)

	var xbtn := _mk_btn("✕", Color(0.45, 0.12, 0.14), Color(1.0, 0.4, 0.4), _close_popups, 32, 14)
	xbtn.custom_minimum_size = Vector2(36, 32)
	hdr.add_child(xbtn)
	return p

func _mk_google_btn(cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  G  |  تسجيل الدخول بـ Google"
	b.custom_minimum_size = Vector2(245, 48)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.11, 0.13, 0.18))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.98, 1.0, 0.97)
	st.border_color = Color(0.26, 0.52, 0.96, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.shadow_size = 10; st.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	var sth: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	sth.bg_color = Color(0.92, 0.95, 1.0, 1.0)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sth)
	b.add_theme_stylebox_override("pressed", sth)
	b.pressed.connect(cb)
	return b

func _mk_input(placeholder: String) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.custom_minimum_size = Vector2(0, 42)
	le.add_theme_font_size_override("font_size", 14)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.13, 0.18, 0.95)
	st.border_color = Color(0.32, 0.38, 0.50, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(9)
	st.content_margin_left = 12; st.content_margin_right = 12
	le.add_theme_stylebox_override("normal", st)
	le.add_theme_color_override("font_color", Color.WHITE)
	return le

func _mk_pill(txt: String, bg: Color, txt_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg; st.set_corner_radius_all(14)
	st.border_color = Color(txt_col.r, txt_col.g, txt_col.b, 0.42); st.set_border_width_all(1)
	st.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", txt_col)
	p.add_child(l)
	return p

func _mk_btn(txt: String, bg: Color, border: Color, cb: Callable, min_h: int = 44, fsize: int = 14) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", fsize)
	_apply_btn_style(b, bg, border)
	b.pressed.connect(cb)
	return b

func _apply_btn_style(b: Button, bg: Color, border: Color) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg; st.border_color = border
	st.set_border_width_all(2); st.set_corner_radius_all(11)
	var sth: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	sth.bg_color = bg.lightened(0.14)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sth)
	b.add_theme_stylebox_override("pressed", sth)
	b.add_theme_color_override("font_color", Color.WHITE)
