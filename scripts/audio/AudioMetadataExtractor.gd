extends RefCounted
class_name AudioMetadataExtractor

static func extract_cover_to_cache(audio_path: String) -> String:
	if audio_path.get_extension().to_lower() != "mp3":
		return ""
	if not FileAccess.file_exists(audio_path):
		return ""
	var file: FileAccess = FileAccess.open(audio_path, FileAccess.READ)
	if file == null:
		return ""
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	var image_bytes: PackedByteArray = _extract_apic_image_bytes(bytes)
	if image_bytes.is_empty():
		return ""
	var image: Image = Image.new()
	# APIC extraction already identifies PNG/JPEG signatures; avoid probing JPEG as PNG.
	var load_error: Error = image.load_png_from_buffer(image_bytes) if image_bytes[0] == 0x89 else image.load_jpg_from_buffer(image_bytes)
	if load_error != OK:
		return ""
	var user_dir: DirAccess = DirAccess.open("user://")
	if user_dir == null:
		return ""
	user_dir.make_dir_recursive("covers")
	var cover_path: String = "user://covers/" + str(hash(audio_path)) + ".png"
	if image.save_png(cover_path) != OK:
		return ""
	return cover_path

static func _extract_apic_image_bytes(bytes: PackedByteArray) -> PackedByteArray:
	if bytes.size() < 10:
		return PackedByteArray()
	if _read_ascii(bytes, 0, 3) != "ID3":
		return PackedByteArray()
	var version: int = int(bytes[3])
	var tag_size: int = _read_synchsafe_int(bytes, 6)
	var offset: int = 10
	var tag_end: int = mini(bytes.size(), offset + tag_size)
	while offset + 10 <= tag_end:
		var frame_id: String = _read_ascii(bytes, offset, 4)
		if frame_id.strip_edges().is_empty():
			break
		var frame_size: int = _read_frame_size(bytes, offset + 4, version)
		var frame_data_start: int = offset + 10
		var frame_data_end: int = mini(frame_data_start + frame_size, tag_end)
		if frame_size <= 0 or frame_data_end <= frame_data_start:
			break
		if frame_id == "APIC":
			return _read_apic_payload(bytes, frame_data_start, frame_data_end)
		offset = frame_data_end
	return PackedByteArray()

static func _read_apic_payload(bytes: PackedByteArray, start: int, end: int) -> PackedByteArray:
	for index: int in range(start, end - 3):
		var is_png: bool = bytes[index] == 0x89 and bytes[index + 1] == 0x50 and bytes[index + 2] == 0x4E and bytes[index + 3] == 0x47
		var is_jpg: bool = bytes[index] == 0xFF and bytes[index + 1] == 0xD8
		if is_png or is_jpg:
			return bytes.slice(index, end)
	return PackedByteArray()

static func _read_ascii(bytes: PackedByteArray, start: int, length: int) -> String:
	var text: String = ""
	for index: int in range(start, mini(start + length, bytes.size())):
		text += String.chr(bytes[index])
	return text

static func _read_synchsafe_int(bytes: PackedByteArray, start: int) -> int:
	return (int(bytes[start]) << 21) | (int(bytes[start + 1]) << 14) | (int(bytes[start + 2]) << 7) | int(bytes[start + 3])

static func _read_frame_size(bytes: PackedByteArray, start: int, version: int) -> int:
	if version == 4:
		return _read_synchsafe_int(bytes, start)
	return (int(bytes[start]) << 24) | (int(bytes[start + 1]) << 16) | (int(bytes[start + 2]) << 8) | int(bytes[start + 3])
