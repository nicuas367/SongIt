@tool
class_name BuiltinSongManifest
extends RefCounted

const SONGS_FOLDER := "res://assets/audio/songs/"
const MANIFEST_PATH := SONGS_FOLDER + "songs_manifest.json"

static func build_manifest_from_folder() -> Array[Dictionary]:
	var songs: Array[Dictionary] = []
	var directory: DirAccess = DirAccess.open(SONGS_FOLDER)
	if directory == null:
		return songs
	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and _is_supported_audio_file(file_name):
			songs.append({
				"title": _title_from_file_name(file_name),
				"path": SONGS_FOLDER.path_join(file_name),
				"source": "builtin",
				"cover_path": ""
			})
		file_name = directory.get_next()
	directory.list_dir_end()
	songs.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return str(first.get("title", "")).naturalnocasecmp_to(str(second.get("title", ""))) < 0)
	return songs

static func save_manifest() -> bool:
	if not Engine.is_editor_hint():
		push_warning("Builtin song manifests can only be written from the editor.")
		return false
	var manifest_file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.WRITE)
	if manifest_file == null:
		push_error("Could not write builtin song manifest: " + MANIFEST_PATH)
		return false
	manifest_file.store_string(JSON.stringify(build_manifest_from_folder(), "\t"))
	return true

static func _is_supported_audio_file(file_name: String) -> bool:
	var extension: String = file_name.get_extension().to_lower()
	return extension == "mp3" or extension == "wav" or extension == "ogg"

static func _title_from_file_name(file_name: String) -> String:
	var title: String = file_name.get_basename().replace("_", " ").replace("-", " ")
	return title.capitalize()
