extends Node
class_name OnlineManager

# ==================== HABOB PRO — ONLINE MULTIPLAYER + FIREBASE ROOMS ====================
# Real-time Godot 4 ENetMultiplayerPeer (LAN / Wi-Fi / Hotspot / Internet IP)
# + Firebase Firestore Live Room Directory (4-Digit Room Code Discovery & Public Room Browser!)

signal room_status_changed(status_msg: String, is_connected: bool)
signal players_list_updated(players: Dictionary)
signal public_rooms_updated(rooms: Array)
signal online_match_starting(seed_val: int, players: Dictionary)

signal remote_player_state(peer_id: int, state: Dictionary)
signal remote_player_fired(peer_id: int, origin: Vector3, hit_pos: Vector3, slot_idx: int)
signal remote_player_hit(target_peer_id: int, dmg: int, is_head: bool, attacker_name: String)
signal remote_player_eliminated(victim_peer_id: int, killer_name: String, victim_name: String, is_head: bool)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 16

var is_online_active: bool = false
var is_host: bool = false
var room_code: String = ""
var local_ip: String = "127.0.0.1"
var local_name: String = "مقاتل هَبوب"
var players: Dictionary = {}

var _http_pub: HTTPRequest
var _http_query: HTTPRequest
var _pending_join_name: String = ""
var _pending_join_code: String = ""

func _ready() -> void:
	local_ip = _detect_local_ip()

	_http_pub = HTTPRequest.new()
	add_child(_http_pub)
	_http_pub.request_completed.connect(_on_http_pub_done)

	_http_query = HTTPRequest.new()
	add_child(_http_query)
	_http_query.request_completed.connect(_on_http_query_done)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_ok)
	multiplayer.connection_failed.connect(_on_connected_fail)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _detect_local_ip() -> String:
	var addrs: PackedStringArray = IP.get_local_addresses()
	for a in addrs:
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	for a in addrs:
		if a.find(".") != -1 and not a.begins_with("127."):
			return a
	return "127.0.0.1"

func get_my_peer_id() -> int:
	if not is_online_active or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func host_room(player_name: String, custom_ip: String = "") -> void:
	leave_room()
	local_name = player_name.strip_edges() if player_name.strip_edges() != "" else "قائد الغرفة"
	local_ip = custom_ip.strip_edges() if custom_ip.strip_edges() != "" else _detect_local_ip()

	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(DEFAULT_PORT, MAX_PLAYERS)
	if err != OK:
		room_status_changed.emit("❌ تعذر فتح السيرفر على المنفذ %d (قد يكون مستخدماً)." % DEFAULT_PORT, false)
		return

	multiplayer.multiplayer_peer = peer
	is_online_active = true
	is_host = true
	room_code = "%04d" % randi_range(1000, 9999)
	players = {1: {"name": local_name, "ready": true}}

	_publish_room_to_firebase()
	room_status_changed.emit("✅ غرفة أونلاين جاهزة! الكود: [%s] • IP: %s" % [room_code, local_ip], true)
	players_list_updated.emit(players)

func join_room_ip(ip: String, player_name: String, port: int = DEFAULT_PORT) -> void:
	leave_room()
	var target_ip: String = ip.strip_edges()
	if target_ip == "":
		room_status_changed.emit("⚠️ أدخل عنوان الـ IP أو كود الغرفة أولاً.", false)
		return
	local_name = player_name.strip_edges() if player_name.strip_edges() != "" else "مقاتل_%d" % randi_range(10, 99)

	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(target_ip, port)
	if err != OK:
		room_status_changed.emit("❌ فشل الاتصال بالعنوان %s" % target_ip, false)
		return

	multiplayer.multiplayer_peer = peer
	is_online_active = true
	is_host = false
	room_status_changed.emit("⏳ جاري الاتصال بالغرفة (%s)..." % target_ip, false)

func join_room_code(code: String, player_name: String) -> void:
	var c: String = code.strip_edges()
	if c.length() < 3:
		room_status_changed.emit("⚠️ أدخل كود الغرفة (4 أرقام) بشكل صحيح.", false)
		return
	if not FirebaseConfig.is_configured():
		room_status_changed.emit("⚠️ Firebase غير مفعّل — استخدم الاتصال المباشر بـ IP.", false)
		return
	_pending_join_code = c
	_pending_join_name = player_name.strip_edges()
	room_status_changed.emit("🔎 جاري البحث عن الغرفة #%s في خوادم هَبوب..." % c, false)
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/rooms/%s?key=%s" % [
		FirebaseConfig.PROJECT_ID, c, FirebaseConfig.API_KEY
	]
	_http_query.request(url, [], HTTPClient.METHOD_GET)

func refresh_public_rooms() -> void:
	if not FirebaseConfig.is_configured():
		public_rooms_updated.emit([])
		return
	_pending_join_code = ""
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/rooms?key=%s" % [
		FirebaseConfig.PROJECT_ID, FirebaseConfig.API_KEY
	]
	_http_query.request(url, [], HTTPClient.METHOD_GET)

func leave_room() -> void:
	if is_host and room_code != "":
		_delete_room_from_firebase(room_code)
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_online_active = false
	is_host = false
	room_code = ""
	players.clear()
	players_list_updated.emit(players)

func host_launch_match() -> void:
	if not is_online_active or not is_host:
		return
	var seed_val: int = randi_range(10000, 999999)
	_rpc_launch_match.rpc(seed_val, players)

@rpc("authority", "call_local", "reliable")
func _rpc_launch_match(seed_val: int, roster: Dictionary) -> void:
	players = roster.duplicate(true)
	online_match_starting.emit(seed_val, players)

func _on_peer_connected(id: int) -> void:
	if is_host:
		players[id] = {"name": "مقاتل_%d" % id, "ready": true}
		_rpc_sync_roster.rpc(players)
		_publish_room_to_firebase()

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players.erase(id)
		players_list_updated.emit(players)
		if is_host:
			_rpc_sync_roster.rpc(players)
			_publish_room_to_firebase()

func _on_connected_ok() -> void:
	var my_id: int = multiplayer.get_unique_id()
	room_status_changed.emit("✅ تم الانضمام للغرفة بنجاح! بانتظار القائد لبدء المعركة...", true)
	_rpc_register_player.rpc_id(1, my_id, local_name)

func _on_connected_fail() -> void:
	leave_room()
	room_status_changed.emit("❌ لم يتمكن من الوصول للغرفة — تأكد من نفس الشبكة (Wi-Fi/Hotspot) أو صحة الـ IP.", false)

func _on_server_disconnected() -> void:
	leave_room()
	room_status_changed.emit("⚠️ تم إغلاق الغرفة من قِبل المضيف.", false)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_player(pid: int, pname: String) -> void:
	if not is_host:
		return
	players[pid] = {"name": pname, "ready": true}
	_rpc_sync_roster.rpc(players)
	_publish_room_to_firebase()

@rpc("authority", "call_local", "reliable")
func _rpc_sync_roster(roster: Dictionary) -> void:
	players = roster.duplicate(true)
	players_list_updated.emit(players)

func broadcast_player_state(state: Dictionary) -> void:
	if not is_online_active or multiplayer.multiplayer_peer == null:
		return
	_rpc_player_state.rpc(get_my_peer_id(), state)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_player_state(pid: int, state: Dictionary) -> void:
	remote_player_state.emit(pid, state)

func broadcast_weapon_fire(origin: Vector3, hit_pos: Vector3, slot_idx: int) -> void:
	if not is_online_active or multiplayer.multiplayer_peer == null:
		return
	_rpc_weapon_fire.rpc(get_my_peer_id(), origin, hit_pos, slot_idx)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_weapon_fire(pid: int, origin: Vector3, hit_pos: Vector3, slot_idx: int) -> void:
	remote_player_fired.emit(pid, origin, hit_pos, slot_idx)

func send_player_hit(target_peer_id: int, dmg: int, is_head: bool, attacker_name: String) -> void:
	if not is_online_active or multiplayer.multiplayer_peer == null:
		return
	_rpc_hit_player.rpc_id(target_peer_id, target_peer_id, dmg, is_head, attacker_name)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hit_player(target_peer_id: int, dmg: int, is_head: bool, attacker_name: String) -> void:
	remote_player_hit.emit(target_peer_id, dmg, is_head, attacker_name)

func broadcast_elimination(victim_peer_id: int, killer_name: String, victim_name: String, is_head: bool) -> void:
	if not is_online_active or multiplayer.multiplayer_peer == null:
		return
	_rpc_eliminated.rpc(victim_peer_id, killer_name, victim_name, is_head)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_eliminated(victim_peer_id: int, killer_name: String, victim_name: String, is_head: bool) -> void:
	remote_player_eliminated.emit(victim_peer_id, killer_name, victim_name, is_head)

func _publish_room_to_firebase() -> void:
	if not FirebaseConfig.is_configured() or room_code == "":
		return
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/rooms/%s?key=%s" % [
		FirebaseConfig.PROJECT_ID, room_code, FirebaseConfig.API_KEY
	]
	var payload: Dictionary = {
		"fields": {
			"code": {"stringValue": room_code},
			"host": {"stringValue": local_name},
			"ip": {"stringValue": local_ip},
			"port": {"integerValue": str(DEFAULT_PORT)},
			"count": {"integerValue": str(players.size())},
			"updated": {"integerValue": str(int(Time.get_unix_time_from_system()))}
		}
	}
	_http_pub.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_PATCH, JSON.stringify(payload))

func _delete_room_from_firebase(code: String) -> void:
	if not FirebaseConfig.is_configured() or code == "":
		return
	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/rooms/%s?key=%s" % [
		FirebaseConfig.PROJECT_ID, code, FirebaseConfig.API_KEY
	]
	_http_pub.request(url, [], HTTPClient.METHOD_DELETE)

func _on_http_pub_done(_res: int, _code: int, _hdrs: PackedStringArray, _body: PackedByteArray) -> void:
	pass

func _on_http_query_done(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
	var txt: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(txt)

	if _pending_join_code != "":
		var jc: String = _pending_join_code
		_pending_join_code = ""
		if code == 200 and parsed is Dictionary and (parsed as Dictionary).has("fields"):
			var f: Dictionary = (parsed as Dictionary)["fields"] as Dictionary
			var ip: String = str((f.get("ip", {}) as Dictionary).get("stringValue", ""))
			var port: int = int(str((f.get("port", {}) as Dictionary).get("integerValue", str(DEFAULT_PORT))))
			if ip != "":
				room_code = jc
				join_room_ip(ip, _pending_join_name, port)
				return
		room_status_changed.emit("❌ لم يتم العثور على غرفة بالكود #%s — تأكد من الكود أو ادخل عبر IP." % jc, false)
		return

	var out: Array = []
	if code == 200 and parsed is Dictionary and (parsed as Dictionary).has("documents"):
		var docs: Array = (parsed as Dictionary)["documents"] as Array
		var now_ts: int = int(Time.get_unix_time_from_system())
		for doc in docs:
			if not (doc is Dictionary) or not (doc as Dictionary).has("fields"):
				continue
			var f: Dictionary = (doc as Dictionary)["fields"] as Dictionary
			var upd: int = int(str((f.get("updated", {}) as Dictionary).get("integerValue", "0")))
			if now_ts - upd > 3600:
				continue
			out.append({
				"code": str((f.get("code", {}) as Dictionary).get("stringValue", "----")),
				"host": str((f.get("host", {}) as Dictionary).get("stringValue", "مضيف")),
				"ip": str((f.get("ip", {}) as Dictionary).get("stringValue", "")),
				"port": int(str((f.get("port", {}) as Dictionary).get("integerValue", str(DEFAULT_PORT)))),
				"count": int(str((f.get("count", {}) as Dictionary).get("integerValue", "1")))
			})
	public_rooms_updated.emit(out)
