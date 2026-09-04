extends Node

const SAVE_PATH: String = "user://player_profile.save"
const AUXILIARY_SAVE_PATHS: PackedStringArray = [
	"user://player_profile.save.tmp",
	"user://player_profile.save.bak"
]
const COVER_CACHE_PATH: String = "user://covers"
const ANALYSIS_CACHE_PATH: String = "user://analysis_cache"

var profile: PlayerProfile = null

func _ready() -> void:
	load_profile()

func load_profile() -> void:
	profile = PlayerProfile.create_default_profile()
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

func save_profile() -> bool:
	if profile == null:
		profile = PlayerProfile.create_default_profile()
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("No s'ha pogut guardar el perfil local.")
		return false
	var json_text: String = JSON.stringify(profile.to_dictionary())
	file.store_string(json_text)
	print("Perfil guardat")
	return true

func reset_profile() -> void:
	reset_all_local_data()

func reset_all_local_data() -> bool:
	profile = PlayerProfile.create_default_profile()
	var reset_succeeded: bool = _delete_file_if_exists(SAVE_PATH)
	for auxiliary_path: String in AUXILIARY_SAVE_PATHS:
		reset_succeeded = _delete_file_if_exists(auxiliary_path) and reset_succeeded
	reset_succeeded = _delete_directory_contents(COVER_CACHE_PATH) and reset_succeeded
	reset_succeeded = _delete_directory_contents(ANALYSIS_CACHE_PATH) and reset_succeeded
	if DirAccess.dir_exists_absolute(ANALYSIS_CACHE_PATH):
		reset_succeeded = (DirAccess.remove_absolute(ANALYSIS_CACHE_PATH) == OK) and reset_succeeded
	return save_profile() and reset_succeeded

func _delete_file_if_exists(path: String) -> bool:
	if not _is_safe_user_path(path):
		push_error("S'ha bloquejat un intent d'esborrar fora de user://")
		return false
	if not FileAccess.file_exists(path):
		return true
	var remove_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if remove_error != OK:
		push_warning("No s'ha pogut esborrar el fitxer local: " + path)
		return false
	return true

func _delete_directory_contents(path: String) -> bool:
	if not _is_safe_user_path(path):
		push_error("S'ha bloquejat un intent d'esborrar fora de user://")
		return false
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return true
	var delete_succeeded: bool = true
	directory.list_dir_begin()
	var entry_name: String = directory.get_next()
	while not entry_name.is_empty():
		var entry_path: String = path.path_join(entry_name)
		if directory.current_is_dir():
			delete_succeeded = _delete_directory_contents(entry_path) and delete_succeeded
			var remove_directory_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(entry_path))
			delete_succeeded = remove_directory_error == OK and delete_succeeded
		else:
			delete_succeeded = _delete_file_if_exists(entry_path) and delete_succeeded
		entry_name = directory.get_next()
	directory.list_dir_end()
	return delete_succeeded

func _is_safe_user_path(path: String) -> bool:
	if path != "user://" and not path.begins_with("user://"):
		return false
	var user_root: String = ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/").to_lower()
	var target_path: String = ProjectSettings.globalize_path(path).simplify_path().replace("\\", "/").to_lower()
	return target_path == user_root or target_path.begins_with(user_root + "/")
