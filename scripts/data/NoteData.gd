extends Resource
class_name NoteData

@export var time: float = 0.0
@export var normalized_position: Vector2 = Vector2(0.5, 0.5)
@export var note_type: String = "tap"
@export var duration: float = 0.0
@export var drag_end_position: Vector2 = Vector2.ZERO
@export var drag_duration: float = 0.0

func setup(
	p_time: float,
	p_position: Vector2,
	p_type: String = "tap",
	p_duration: float = 0.0,
	p_drag_end_position: Vector2 = Vector2.ZERO,
	p_drag_duration: float = 0.0
) -> NoteData:
	time = p_time
	normalized_position = p_position
	note_type = p_type
	duration = p_duration
	drag_end_position = p_drag_end_position
	drag_duration = maxf(p_drag_duration, 0.0)
	return self
