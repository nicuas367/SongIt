extends Node

const SAVE_PATH: String = "user://player_profile.save"

var profile: PlayerProfile = null

func _ready() -> void:
	load_profile()

func load_profile() -> void:
	profile = PlayerProfile.new()
	if not FileAccess.file_exists(SAVE_PATH):
		save_profile()
		print("Perfil carregat")
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("No s'ha pogut obrir el perfil. S'usaran valors per defecte.")
		return
	var json_text: String = file.get_as_text()
	var parsed: Variant = JSON.parse_string(json_text)
	if parsed is Dictionary:
		profile.from_dictionary(parsed as Dictionary)
	else:
		push_warning("El perfil guardat no és vàlid. S'usaran valors per defecte.")
	print("Perfil carregat")

func save_profile() -> void:
	if profile == null:
		profile = PlayerProfile.new()
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("No s'ha pogut guardar el perfil local.")
		return
	var json_text: String = JSON.stringify(profile.to_dictionary())
	file.store_string(json_text)
	print("Perfil guardat")

func reset_profile() -> void:
	profile = PlayerProfile.new()
	save_profile()
