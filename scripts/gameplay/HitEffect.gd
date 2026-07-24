extends Node2D
class_name HitEffect

@onready var circle: Line2D = $Circle

const MAX_RADIUS: float = 130.0
const POINT_COUNT: int = 64
const DURATION: float = 0.35

func setup(effect_position: Vector2, color: Color) -> void:
	global_position = effect_position
	_create_circle()
	circle.default_color = color
	circle.modulate.a = 1.0
	scale = Vector2.ONE * 0.12
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE, DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(circle, "modulate:a", 0.0, DURATION).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)

func _create_circle() -> void:
	circle.clear_points()
	circle.width = 7.0
	circle.closed = true
	for i: int in range(POINT_COUNT):
		var angle: float = TAU * float(i) / float(POINT_COUNT)
		circle.add_point(Vector2(cos(angle), sin(angle)) * MAX_RADIUS)
