extends Node3D

# ==================== HABOB PRO — STAGE 5 MASTER CONTROLLER ====================
# Flow: Fullscreen Key-Art Login (No 3D Player!) -> 3D Lobby + Online Rooms -> Battle Royale / Training

var _font: Font
var _firebase: FirebaseService
var _online: OnlineManager
var _stage: Lobby3DStage
var _login_ui: LoginUI
var _lobby_ui: LobbyUI
var _training: TrainingGround
var _br_match: BattleRoyaleMatch

var _current_profile: Dictionary = {}
var _current_is_cloud: bool = false

func _ready() -> void:
	var ar_font: FontFile = load("res://fonts/NotoKufiArabic-Bold.ttf") as FontFile
	var lat_font: FontFile = load("res://fonts/NotoSans-Bold.ttf") as FontFile
	if ar_font != null and lat_font != null:
		ar_font.fallbacks = [lat_font]
	_font = ar_font

	_firebase = FirebaseService.new()
	_firebase.name = "FirebaseService"
	add_child(_firebase)

	_online = OnlineManager.new()
	_online.name = "OnlineManager"
	add_child(_online)

	_stage = Lobby3DStage.new()
	_stage.name = "Lobby3DStage"
	add_child(_stage)
	# Hide 3D player stage completely on the Free Fire Key-Art Login Screen!
	_stage.visible = false
	_stage.set_process(false)
	_stage.set_process_unhandled_input(false)

	_login_ui = LoginUI.new()
	add_child(_login_ui)
	_login_ui.setup(_font, _firebase)

	_lobby_ui = LobbyUI.new()
	add_child(_lobby_ui)
	_lobby_ui.setup(_font, _firebase, _stage, _online)
	_lobby_ui.visible = false

	_firebase.auth_succeeded.connect(_on_auth_succeeded)
	_lobby_ui.logout_requested.connect(_on_logout_requested)
	_lobby_ui.quality_changed.connect(_stage.apply_quality_preset)
	_lobby_ui.music_volume_changed.connect(_stage.set_music_volume_linear)
	_lobby_ui.start_match_requested.connect(_on_start_match)
	_online.online_match_starting.connect(_on_online_match_starting)

func _on_auth_succeeded(profile: Dictionary, is_cloud: bool) -> void:
	_current_profile = profile
	_current_is_cloud = is_cloud
	_login_ui.visible = false
	_stage.visible = true
	_stage.set_process(true)
	_stage.set_process_unhandled_input(true)
	_stage.set_login_camera_mode(false)
	if _stage.camera != null:
		_stage.camera.make_current()
	_lobby_ui.set_profile(_current_profile, _current_is_cloud)
	_lobby_ui.visible = true

func _on_logout_requested() -> void:
	_online.leave_room()
	_firebase.logout()
	_lobby_ui.visible = false
	_stage.visible = false
	_stage.set_process(false)
	_stage.set_process_unhandled_input(false)
	_login_ui.visible = true

func _hide_lobby_stage() -> void:
	_lobby_ui.visible = false
	_stage.visible = false
	_stage.set_process(false)
	_stage.set_process_unhandled_input(false)
	_stage.set_music_volume_linear(0.0)
	if _stage.camera != null:
		_stage.camera.current = false

func _restore_lobby_stage() -> void:
	_stage.visible = true
	_stage.set_process(true)
	_stage.set_process_unhandled_input(true)
	if _stage.camera != null:
		_stage.camera.make_current()
	_stage.set_music_volume_linear(0.75)
	_lobby_ui.visible = true

func _on_start_match(mode_id: String) -> void:
	if mode_id == "online":
		if _online.is_online_active and _online.is_host:
			_online.host_launch_match()
		else:
			_lobby_ui.open_online_modal()
	elif mode_id == "br":
		_enter_battle_royale(0, false)
	else:
		_enter_training_ground()

func _on_online_match_starting(seed_val: int, _roster: Dictionary) -> void:
	_enter_battle_royale(seed_val, true)

func _enter_training_ground() -> void:
	_hide_lobby_stage()
	_training = TrainingGround.new()
	_training.setup(_font)
	add_child(_training)
	_training.activate_camera()
	_training.exit_to_lobby.connect(_exit_training_ground)

func _exit_training_ground() -> void:
	if _training != null:
		_training.queue_free()
		_training = null
	_restore_lobby_stage()

func _enter_battle_royale(seed_val: int = 0, online_mode: bool = false) -> void:
	_hide_lobby_stage()
	if _br_match != null:
		_br_match.queue_free()
		_br_match = null
	_br_match = BattleRoyaleMatch.new()
	var my_nick: String = str(_current_profile.get("nickname", "مقاتل هَبوب"))
	_br_match.setup(_font, _online if online_mode else null, my_nick, seed_val)
	add_child(_br_match)
	_br_match.activate_camera()
	_br_match.exit_to_lobby.connect(_exit_battle_royale)
	_br_match.restart_match_requested.connect(_restart_battle_royale)

func _apply_match_rewards(rewards: Dictionary) -> void:
	if rewards.is_empty():
		return
	var g_add: int = int(rewards.get("gold", 0))
	var xp_add: int = int(rewards.get("xp", 0))
	if g_add <= 0 and xp_add <= 0:
		return
	_current_profile["gold"] = int(_current_profile.get("gold", 1500)) + g_add
	var cur_lvl: int = int(_current_profile.get("level", 1))
	var cur_xp: int = int(_current_profile.get("xp", 0)) + xp_add
	while cur_xp >= cur_lvl * 500:
		cur_xp -= cur_lvl * 500
		cur_lvl += 1
	_current_profile["level"] = cur_lvl
	_current_profile["xp"] = cur_xp
	_firebase.save_profile_to_cloud(_current_profile)
	_lobby_ui.set_profile(_current_profile, _current_is_cloud)
	_lobby_ui.show_toast_message("🪙 تمت إضافة +%d ذهب و +%d XP لحسابك!" % [g_add, xp_add])

func _exit_battle_royale(rewards: Dictionary) -> void:
	if _br_match != null:
		_br_match.queue_free()
		_br_match = null
	_restore_lobby_stage()
	_apply_match_rewards(rewards)

func _restart_battle_royale(rewards: Dictionary) -> void:
	_apply_match_rewards(rewards)
	var was_online: bool = _online.is_online_active
	if _br_match != null:
		_br_match.queue_free()
		_br_match = null
	if was_online and _online.is_host:
		_online.host_launch_match()
	else:
		_enter_battle_royale(0, false)
