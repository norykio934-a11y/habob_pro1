extends Node
class_name FirebaseService

# ==================== FIREBASE AUTH + GOOGLE ACCOUNT + FIRESTORE PROFILE ====================
signal auth_succeeded(profile: Dictionary, is_cloud: bool)
signal auth_failed(error_msg: String)

const SESSION_PATH: String = "user://habob_session.json"

var id_token: String = ""
var local_id: String = ""
var user_email: String = ""
var current_profile: Dictionary = {}
var is_cloud_connected: bool = false

var _http_auth: HTTPRequest
var _http_db: HTTPRequest
var _pending_nickname: String = ""
var _pending_email: String = ""
var _google_auto_signup: bool = false
var _pending_pass: String = ""

func _ready() -> void:
	_http_auth = HTTPRequest.new()
	add_child(_http_auth)
	_http_auth.request_completed.connect(_on_auth_completed)

	_http_db = HTTPRequest.new()
	add_child(_http_db)
	_http_db.request_completed.connect(_on_db_completed)

func has_saved_session() -> bool:
	return FileAccess.file_exists(SESSION_PATH)

func get_saved_profile_preview() -> Dictionary:
	if not FileAccess.file_exists(SESSION_PATH):
		return {}
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

func resume_saved_session() -> void:
	var saved: Dictionary = get_saved_profile_preview()
	if saved.is_empty():
		login_as_guest("")
		return
	current_profile = saved
	id_token = str(saved.get("_id_token", ""))
	local_id = str(saved.get("uid", ""))
	user_email = str(saved.get("email", ""))
	is_cloud_connected = (id_token != "" and FirebaseConfig.is_configured())
	auth_succeeded.emit(current_profile, is_cloud_connected)

func login_as_guest(custom_name: String = "") -> void:
	var nick: String = custom_name.strip_edges()
	if nick == "":
		nick = "مقاتل_%d" % randi_range(1000, 9999)
	current_profile = _default_profile("guest_%d" % Time.get_unix_time_from_system(), "", nick, "guest")
	is_cloud_connected = false
	_save_local_session()
	auth_succeeded.emit(current_profile, false)

func sign_in_with_google_account(gmail: String, display_name: String = "") -> void:
	var em: String = gmail.strip_edges().to_lower()
	if not em.contains("@"):
		auth_failed.emit("أدخل بريد Gmail صحيح (مثل name@gmail.com).")
		return
	var nk: String = display_name.strip_edges()
	if nk == "":
		nk = em.split("@")[0]
	if not FirebaseConfig.is_configured():
		current_profile = _default_profile("google_%s" % em.md5_text().substr(0, 10), em, nk, "google")
		is_cloud_connected = false
		_save_local_session()
		auth_succeeded.emit(current_profile, false)
		return
	_pending_email = em
	_pending_nickname = nk
	_pending_pass = "GAuth_" + em.md5_text().substr(0, 14) + "#99"
	_google_auto_signup = true
	var url: String = "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" + FirebaseConfig.API_KEY
	var body: String = JSON.stringify({"email": em, "password": _pending_pass, "returnSecureToken": true})
	var err: int = _http_auth.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		current_profile = _default_profile("google_%s" % em.md5_text().substr(0, 10), em, nk, "google")
		_save_local_session()
		auth_succeeded.emit(current_profile, false)

func sign_in_email(email: String, password: String) -> void:
	var em: String = email.strip_edges()
	if em == "" or password.length() < 6:
		auth_failed.emit("أدخل بريداً إلكترونياً صحيحاً وكلمة مرور (6 أحرف على الأقل).")
		return
	if not FirebaseConfig.is_configured():
		auth_failed.emit("إعدادات Firebase غير مفعلة — يمكنك الدخول كضيف.")
		return
	_google_auto_signup = false
	_pending_email = em
	_pending_nickname = em.split("@")[0]
	var url: String = "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" + FirebaseConfig.API_KEY
	var body: String = JSON.stringify({"email": em, "password": password, "returnSecureToken": true})
	var err: int = _http_auth.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		auth_failed.emit("تعذّر الاتصال بالإنترنت — جرّب الدخول كضيف.")

func sign_up_email(email: String, password: String, nickname: String) -> void:
	var em: String = email.strip_edges()
	var nk: String = nickname.strip_edges()
	if em == "" or password.length() < 6:
		auth_failed.emit("أدخل بريداً إلكترونياً صحيحاً وكلمة مرور (6 أحرف على الأقل).")
		return
	if nk == "":
		nk = em.split("@")[0]
	if not FirebaseConfig.is_configured():
		auth_failed.emit("إعدادات Firebase غير مفعلة — يمكنك الدخول كضيف.")
		return
	_google_auto_signup = false
	_pending_email = em
	_pending_nickname = nk
	var url: String = "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + FirebaseConfig.API_KEY
	var body: String = JSON.stringify({"email": em, "password": password, "returnSecureToken": true})
	var err: int = _http_auth.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		auth_failed.emit("تعذّر الاتصال بالإنترنت — جرّب الدخول كضيف.")

func logout() -> void:
	id_token = ""
	local_id = ""
	is_cloud_connected = false

func save_profile_to_cloud(prof: Dictionary) -> void:
	current_profile = prof
	_save_local_session()
	if not is_cloud_connected or local_id == "" or id_token == "" or not FirebaseConfig.is_configured():
		return
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/players/%s" % [
		FirebaseConfig.PROJECT_ID, local_id
	]
	var fields: Dictionary = {
		"nickname": {"stringValue": str(prof.get("nickname", "مقاتل هَبوب"))},
		"level": {"integerValue": str(int(prof.get("level", 1)))},
		"xp": {"integerValue": str(int(prof.get("xp", 0)))},
		"gold": {"integerValue": str(int(prof.get("gold", 1500)))},
		"diamonds": {"integerValue": str(int(prof.get("diamonds", 50)))},
		"equipped_skin": {"stringValue": str(prof.get("equipped_skin", "nomad_default"))},
		"equipped_weapon": {"stringValue": str(prof.get("equipped_weapon", "akm"))},
		"provider": {"stringValue": str(prof.get("provider", "email"))}
	}
	var payload: String = JSON.stringify({"fields": fields})
	var headers: PackedStringArray = [
		"Content-Type: application/json",
		"Authorization: Bearer " + id_token
	]
	_http_db.request(url, headers, HTTPClient.METHOD_PATCH, payload)

func _on_auth_completed(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
	var txt: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(txt)
	if code == 200 and parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		id_token = str(d.get("idToken", ""))
		local_id = str(d.get("localId", ""))
		user_email = str(d.get("email", _pending_email))
		is_cloud_connected = true
		var prov: String = "google" if _google_auto_signup else "email"
		_google_auto_signup = false
		var nick: String = _pending_nickname if _pending_nickname != "" else user_email.split("@")[0]
		current_profile = _default_profile(local_id, user_email, nick, prov)
		current_profile["_id_token"] = id_token
		_save_local_session()
		_fetch_cloud_profile()
		auth_succeeded.emit(current_profile, true)
	else:
		if _google_auto_signup:
			_google_auto_signup = false
			var url: String = "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + FirebaseConfig.API_KEY
			var body_s: String = JSON.stringify({"email": _pending_email, "password": _pending_pass, "returnSecureToken": true})
			if _http_auth.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body_s) == OK:
				return
			current_profile = _default_profile("google_%s" % _pending_email.md5_text().substr(0, 10), _pending_email, _pending_nickname, "google")
			_save_local_session()
			auth_succeeded.emit(current_profile, false)
			return

		var msg: String = "خطأ في البريد الإلكتروني أو كلمة المرور."
		if parsed is Dictionary and (parsed as Dictionary).has("error"):
			var emsg: String = str(((parsed as Dictionary)["error"] as Dictionary).get("message", ""))
			if emsg.contains("EMAIL_EXISTS"):
				msg = "هذا البريد مسجّل مسبقاً — جرّب تسجيل الدخول."
			elif emsg.contains("INVALID_LOGIN") or emsg.contains("INVALID_PASSWORD") or emsg.contains("EMAIL_NOT_FOUND"):
				msg = "البريد الإلكتروني أو كلمة المرور غير صحيحة."
			elif emsg.contains("WEAK_PASSWORD"):
				msg = "كلمة المرور ضعيفة جداً (استخدم 6 أحرف على الأقل)."
		auth_failed.emit(msg)

func _fetch_cloud_profile() -> void:
	if local_id == "" or id_token == "":
		return
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/players/%s" % [
		FirebaseConfig.PROJECT_ID, local_id
	]
	_http_db.request(url, ["Authorization: Bearer " + id_token], HTTPClient.METHOD_GET)

func _on_db_completed(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	if not d.has("fields"):
		return
	var f: Dictionary = d["fields"] as Dictionary
	if f.has("nickname"): current_profile["nickname"] = str((f["nickname"] as Dictionary).get("stringValue", current_profile["nickname"]))
	if f.has("level"): current_profile["level"] = int(str((f["level"] as Dictionary).get("integerValue", "1")))
	if f.has("xp"): current_profile["xp"] = int(str((f["xp"] as Dictionary).get("integerValue", "0")))
	if f.has("gold"): current_profile["gold"] = int(str((f["gold"] as Dictionary).get("integerValue", "1500")))
	if f.has("diamonds"): current_profile["diamonds"] = int(str((f["diamonds"] as Dictionary).get("integerValue", "50")))
	if f.has("equipped_skin"): current_profile["equipped_skin"] = str((f["equipped_skin"] as Dictionary).get("stringValue", "nomad_default"))
	if f.has("equipped_weapon"): current_profile["equipped_weapon"] = str((f["equipped_weapon"] as Dictionary).get("stringValue", "akm"))
	_save_local_session()

func _default_profile(uid: String, em: String, nick: String, prov: String = "guest") -> Dictionary:
	return {
		"uid": uid,
		"email": em,
		"nickname": nick,
		"provider": prov,
		"level": 1,
		"xp": 120,
		"gold": 1500,
		"diamonds": 50,
		"equipped_skin": "nomad_default",
		"equipped_weapon": "akm"
	}

func _save_local_session() -> void:
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(current_profile))
		f.close()
