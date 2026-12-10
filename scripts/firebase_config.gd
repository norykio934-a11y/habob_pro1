extends Node
class_name FirebaseConfig

# ==================== إعدادات ربط FIREBASE للمشروع ====================
const API_KEY: String = "AIzaSyDgWAI51FQIW8AnAsGkovfgtXZfTdMZQY8"
const PROJECT_ID: String = "hobob-b99f6"

static func is_configured() -> bool:
	return API_KEY.strip_edges().length() > 10 and PROJECT_ID.strip_edges().length() > 2
