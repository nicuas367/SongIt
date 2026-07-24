extends Resource
class_name NoteData

@export var time: float = 0.0
@export var normalized_position: Vector2 = Vector2(0.5, 0.5)
@export var note_type: String = "tap"
@export var duration: float = 0.0

func setup(p_time: float, p_position: Vector2, p_type: String = "tap", p_duration: float = 0.0) -> NoteData:
	time = p_time
	normalized_position = p_position
	note_type = p_type
	duration = p_duration
	return self
