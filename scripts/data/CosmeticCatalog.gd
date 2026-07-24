extends RefCounted
class_name CosmeticCatalog

static func get_note_colors() -> Array[Dictionary]:
	var colors: Array[Dictionary] = [
		{"id": "purple", "name": "Lila Song it", "color": Color("#7A35FF"), "price": 0},
		{"id": "blue", "name": "Blau Neon", "color": Color("#2D9CFF"), "price": 50},
		{"id": "green", "name": "Verd Beat", "color": Color("#2DFF88"), "price": 75},
		{"id": "pink", "name": "Rosa Pop", "color": Color("#FF4FD8"), "price": 100},
		{"id": "gold", "name": "Daurat Pro", "color": Color("#FFD447"), "price": 150}
	]
	return colors

static func get_note_color_by_id(color_id: String) -> Dictionary:
	for item: Dictionary in get_note_colors():
		if str(item.get("id", "")) == color_id:
			return item
	return {}

static func get_note_color_value(color_id: String) -> Color:
	var item: Dictionary = get_note_color_by_id(color_id)
	if item.is_empty():
		return Color("#7A35FF")
	var value: Variant = item.get("color", Color("#7A35FF"))
	if value is Color:
		return value as Color
	return Color("#7A35FF")
