class_name ResolveError
extends RefCounted

enum Code { NONE, NO_MATCH, NETWORK, TIMEOUT, RATE_LIMITED, LOGIN_REQUIRED, BOT_CHECK, GEO_BLOCKED, AGE_RESTRICTED, VIDEO_UNAVAILABLE, NO_AUDIO_STREAM, PROVIDER_DOWN, INVALID_RESPONSE, UNKNOWN }

static func from_response(status: int, reason: String = "") -> String:
	var text := reason.to_lower()
	if text.contains("bot") or text.contains("captcha"): return "bot_check"
	if text.contains("login_required") or text.contains("sign in") or text.contains("sign_in"): return "login_required"
	if text.contains("age"): return "age_restricted"
	if text.contains("country") or text.contains("region"): return "geo_blocked"
	if status == 429: return "rate_limited"
	if status == 403: return "bot_check"
	if status >= 500: return "provider_down"
	if text.contains("unavailable") or text.contains("unplayable"): return "video_unavailable"
	return "invalid_response"

static func message(code: String) -> String:
	match code:
		"no_match", "no_audio_stream": return "No s'ha trobat una versió compatible."
		"login_required", "bot_check", "rate_limited": return "YouTube ha bloquejat temporalment la petició."
		"video_unavailable", "age_restricted", "geo_blocked": return "Vídeo no disponible."
		"offline", "network": return "Sense connexió."
	return "No s'ha pogut obtenir l'àudio."
