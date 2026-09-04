extends Node2D
class_name RhythmNote

signal note_hit(result: String, score_value: int, note: Node)
signal note_missed(note: Node)

@onready var target_circle: Line2D = $TargetCircle
@onready var fill_circle: Polygon2D = $FillCircle
@onready var hold_progress_circle: Line2D = $HoldProgressCircle
@onready var hold_tail: Line2D = $HoldTail
@onready var hold_tail_progress: Line2D = $HoldTailProgress
@onready var double_outer_ring: Line2D = $DoubleOuterRing
@onready var double_inner_ring: Line2D = $DoubleInnerRing
@onready var double_dot_a: Polygon2D = $DoubleDotA
@onready var double_dot_b: Polygon2D = $DoubleDotB
@onready var drag_path: Line2D = $DragPath
@onready var drag_progress_path: Line2D = $DragProgressPath
@onready var drag_end_circle: Line2D = $DragEndCircle

var target_time: float = 0.0
var approach_time: float = 1.2
var target_radius: float = 90.0
var min_radius: float = 10.0
var hit_radius: float = 100.0
var perfect_window: float = 0.08
var good_window: float = 0.18
var current_song_time: float = 0.0
var was_judged: bool = false
var can_be_pressed: bool = true
var note_color: Color = Color("#7A35FF")
var note_type: String = "tap"
var hold_duration: float = 0.0
var hold_started: bool = false
var hold_start_time: float = 0.0
var hold_completed: bool = false
var is_being_held: bool = false
var double_tap_count: int = 0
var double_tap_required: int = 2
var double_tap_window: float = 0.28
var first_tap_time: float = 0.0
var double_pulse_tween: Tween = null
var drag_end_position: Vector2 = Vector2.ZERO
var drag_duration: float = 0.0
var drag_started: bool = false
var drag_completed: bool = false
var is_dragging: bool = false
var drag_start_time: float = 0.0
var drag_progress: float = 0.0
var drag_tolerance: float = 75.0
var drag_initial_result: String = "Good"
var drag_outside_time: float = 0.0
var drag_last_update_time: float = 0.0
var drag_accuracy_total: float = 0.0
var drag_accuracy_samples: int = 0
var drag_last_pointer_position: Vector2 = Vector2.ZERO

const WHITE: Color = SongItTheme.WHITE
const CIRCLE_POINTS: int = 96
const HOLD_TAIL_START: float = 100.0
const HOLD_TAIL_LENGTH: float = 110.0
const DRAG_END_RADIUS: float = 56.0
const DRAG_OUTSIDE_GRACE: float = 0.18

func setup(
	p_target_time: float,
	p_position: Vector2,
	p_approach_time: float,
	p_note_color: Color = Color("#7A35FF"),
	p_note_type: String = "tap",
	p_hold_duration: float = 0.0,
	p_drag_end_position: Vector2 = Vector2.ZERO,
	p_drag_duration: float = 0.0
) -> void:
	target_time = p_target_time
	position = p_position
	approach_time = p_approach_time
	note_color = p_note_color
	note_type = p_note_type
	hold_duration = maxf(p_hold_duration, 0.0)
	drag_end_position = p_drag_end_position
	drag_duration = maxf(p_drag_duration, 0.1) if note_type == "drag" else 0.0

func _ready() -> void:
	_draw_all_note_lines()
	_apply_note_type_visuals()
	_update_fill_circle(min_radius)

func update_note(song_time: float) -> void:
	if was_judged:
		return
	current_song_time = song_time
	var spawn_time: float = target_time - approach_time
	var progress: float = clampf((song_time - spawn_time) / approach_time, 0.0, 1.4)
	var visual_progress: float = clampf(progress, 0.0, 1.0)
	var radius: float = lerpf(min_radius, target_radius, visual_progress)
	_update_fill_circle(radius)
	if note_type == "hold" and hold_started:
		var held_time: float = song_time - hold_start_time
		var required_time: float = maxf(hold_duration, 0.1)
		_update_hold_progress(held_time / required_time)
		if held_time >= required_time:
			_complete_hold("Perfect", 150)
			return
	if note_type == "double" and double_tap_count == 1:
		if song_time > first_tap_time + double_tap_window:
			_complete_double("Miss", 0)
			return
	if note_type == "double" and double_tap_count > 0:
		return
	if note_type == "drag" and drag_started:
		if is_dragging:
			update_drag(song_time, drag_last_pointer_position)
		return
	if not hold_started and song_time > target_time + good_window:
		_auto_miss()

func judge_press() -> void:
	if was_judged or not can_be_pressed:
		return
	if note_type == "double":
		_judge_double_press()
		return
	if note_type == "hold":
		return
	if note_type == "drag":
		return
	var delta: float = absf(current_song_time - target_time)
	was_judged = true
	can_be_pressed = false
	if delta <= perfect_window:
		note_hit.emit("Perfect", 100, self)
	elif delta <= good_window:
		note_hit.emit("Good", 60, self)
	else:
		note_hit.emit("Miss", 0, self)
	queue_free()

func _judge_double_press() -> void:
	var delta: float = absf(current_song_time - target_time)
	if double_tap_count == 0:
		if delta > good_window:
			_complete_double("Miss", 0)
			return
		double_tap_count = 1
		first_tap_time = current_song_time
		_show_double_first_tap_feedback()
		return
	if double_tap_count == 1:
		var second_delta: float = current_song_time - first_tap_time
		if second_delta <= double_tap_window:
			if delta <= perfect_window:
				_complete_double("Perfect", 130)
			else:
				_complete_double("Good", 80)
		else:
			_complete_double("Miss", 0)

func _complete_double(result: String, score_value: int) -> void:
	if was_judged:
		return
	was_judged = true
	can_be_pressed = false
	note_hit.emit(result, score_value, self)
	queue_free()

func start_hold(song_time: float) -> void:
	if was_judged:
		return
	var delta: float = absf(song_time - target_time)
	if delta > good_window:
		was_judged = true
		can_be_pressed = false
		note_hit.emit("Miss", 0, self)
		queue_free()
		return
	hold_started = true
	is_being_held = true
	hold_start_time = song_time
	current_song_time = song_time
	can_be_pressed = false
	_update_hold_progress(0.0)
	fill_circle.modulate = Color(1, 1, 1, 0.82)

func release_hold(song_time: float) -> void:
	if was_judged or not hold_started:
		return
	is_being_held = false
	var held_time: float = song_time - hold_start_time
	var required_time: float = maxf(hold_duration, 0.1)
	if held_time >= required_time * 0.85:
		_complete_hold("Perfect", 150)
	elif held_time >= required_time * 0.55:
		_complete_hold("Good", 80)
	else:
		_complete_hold("Miss", 0)

func _complete_hold(result: String, score_value: int) -> void:
	if was_judged:
		return
	was_judged = true
	hold_completed = result != "Miss"
	is_being_held = false
	can_be_pressed = false
	note_hit.emit(result, score_value, self)
	queue_free()

func start_drag(song_time: float, pointer_position: Vector2) -> bool:
	if was_judged or note_type != "drag" or drag_started:
		return false
	if global_position.distance_to(pointer_position) > hit_radius:
		return false
	var delta: float = absf(song_time - target_time)
	if delta > good_window:
		_complete_drag("Miss", 0)
		return false
	drag_started = true
	is_dragging = true
	drag_start_time = song_time
	drag_last_update_time = song_time
	drag_last_pointer_position = pointer_position
	drag_initial_result = "Perfect" if delta <= perfect_window else "Good"
	can_be_pressed = false
	drag_progress_path.visible = true
	fill_circle.modulate = Color(1, 1, 1, 0.82)
	_update_drag_progress(0.0)
	return true

func update_drag(song_time: float, pointer_position: Vector2) -> void:
	if was_judged or not is_dragging:
		return
	drag_last_pointer_position = pointer_position
	var elapsed_since_update: float = maxf(song_time - drag_last_update_time, 0.0)
	drag_last_update_time = song_time
	drag_progress = clampf((song_time - drag_start_time) / maxf(drag_duration, 0.1), 0.0, 1.0)
	var expected_position: Vector2 = global_position.lerp(_get_drag_end_global_position(), drag_progress)
	var pointer_distance: float = pointer_position.distance_to(expected_position)
	drag_accuracy_total += clampf(pointer_distance / maxf(drag_tolerance, 1.0), 0.0, 2.0)
	drag_accuracy_samples += 1
	if pointer_distance > drag_tolerance:
		drag_outside_time += elapsed_since_update
	else:
		drag_outside_time = 0.0
	_update_drag_progress(drag_progress)
	if drag_outside_time > DRAG_OUTSIDE_GRACE:
		_complete_drag("Miss", 0)
		return
	if drag_progress >= 0.98 and pointer_position.distance_to(_get_drag_end_global_position()) <= drag_tolerance:
		_complete_successful_drag()

func release_drag(song_time: float, pointer_position: Vector2) -> void:
	if was_judged or not drag_started:
		return
	update_drag(song_time, pointer_position)
	if was_judged:
		return
	var near_end: bool = pointer_position.distance_to(_get_drag_end_global_position()) <= drag_tolerance
	if drag_progress >= 0.90 and near_end:
		_complete_successful_drag()
	else:
		_complete_drag("Miss", 0)

func cancel_drag() -> void:
	if was_judged or note_type != "drag":
		return
	was_judged = true
	can_be_pressed = false
	is_dragging = false
	drag_progress_path.visible = false

func _complete_successful_drag() -> void:
	var average_error: float = drag_accuracy_total / maxf(float(drag_accuracy_samples), 1.0)
	if drag_initial_result == "Perfect" and average_error <= 0.65:
		_complete_drag("Perfect", 170)
	else:
		_complete_drag("Good", 100)

func _complete_drag(result: String, score_value: int) -> void:
	if was_judged:
		return
	was_judged = true
	drag_completed = result != "Miss"
	is_dragging = false
	can_be_pressed = false
	drag_progress_path.visible = false
	note_hit.emit(result, score_value, self)
	queue_free()

func _get_drag_end_global_position() -> Vector2:
	return to_global(drag_end_position - position)

func _auto_miss() -> void:
	if was_judged:
		return
	was_judged = true
	can_be_pressed = false
	note_missed.emit(self)
	queue_free()

func _draw_all_note_lines() -> void:
	_draw_circle_line(target_circle, target_radius, WHITE, 5.0)
	_draw_circle_line(hold_progress_circle, target_radius + 18.0, SongItTheme.PURPLE_LIGHT, 9.0)
	_draw_circle_line(double_outer_ring, target_radius + 18.0, WHITE, 5.0)
	_draw_circle_line(double_inner_ring, target_radius - 22.0, SongItTheme.PURPLE_LIGHT, 4.0)
	_setup_hold_tail()
	_setup_double_dots()
	_setup_drag_visuals()

func _draw_circle_line(line: Line2D, radius: float, color: Color, width: float) -> void:
	line.clear_points()
	line.closed = true
	line.default_color = color
	line.width = width
	for i: int in range(CIRCLE_POINTS):
		var angle: float = TAU * float(i) / float(CIRCLE_POINTS)
		var point: Vector2 = Vector2(cos(angle), sin(angle)) * radius
		line.add_point(point)

func _draw_arc_line(line: Line2D, radius: float, color: Color, width: float, progress: float) -> void:
	var clamped_progress: float = clampf(progress, 0.0, 1.0)
	line.clear_points()
	line.closed = clamped_progress >= 1.0
	line.default_color = color
	line.width = width
	var visible_progress: float = clamped_progress
	var point_count: int = maxi(int(72.0 * maxf(visible_progress, 0.04)), 3)
	if clamped_progress <= 0.0:
		visible_progress = 1.0
		point_count = CIRCLE_POINTS
		line.modulate = Color(1, 1, 1, 0.28)
	else:
		line.modulate = Color(1, 1, 1, 1)
	for i: int in range(point_count + 1):
		var fraction: float = float(i) / float(point_count)
		var angle: float = -PI / 2.0 + TAU * fraction * visible_progress
		var point: Vector2 = Vector2(cos(angle), sin(angle)) * radius
		line.add_point(point)

func _draw_small_filled_circle(poly: Polygon2D, radius: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(32):
		var angle: float = TAU * float(i) / 32.0
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	poly.polygon = points
	poly.color = color

func _setup_hold_tail() -> void:
	hold_tail.clear_points()
	hold_tail.width = 12.0
	hold_tail.default_color = Color(1, 1, 1, 0.6)
	hold_tail.add_point(Vector2(0.0, HOLD_TAIL_START))
	hold_tail.add_point(Vector2(0.0, HOLD_TAIL_START + HOLD_TAIL_LENGTH))
	_update_hold_tail_progress(0.0)

func _update_hold_tail_progress(progress: float) -> void:
	var clamped_progress: float = clampf(progress, 0.0, 1.0)
	hold_tail_progress.clear_points()
	hold_tail_progress.width = 12.0
	hold_tail_progress.default_color = SongItTheme.PURPLE_LIGHT
	hold_tail_progress.add_point(Vector2(0.0, HOLD_TAIL_START))
	hold_tail_progress.add_point(Vector2(0.0, HOLD_TAIL_START + HOLD_TAIL_LENGTH * maxf(clamped_progress, 0.04)))
	hold_tail_progress.modulate = Color(1, 1, 1, 0.35 if clamped_progress <= 0.0 else 1.0)

func _setup_double_dots() -> void:
	double_dot_a.position = Vector2(-25.0, 0.0)
	double_dot_b.position = Vector2(25.0, 0.0)
	double_dot_a.scale = Vector2.ONE
	double_dot_b.scale = Vector2.ONE
	double_dot_a.modulate = Color.WHITE
	double_dot_b.modulate = Color.WHITE
	_draw_small_filled_circle(double_dot_a, 14.0, WHITE)
	_draw_small_filled_circle(double_dot_b, 14.0, WHITE)

func _setup_drag_visuals() -> void:
	var local_end: Vector2 = drag_end_position - position
	drag_path.clear_points()
	drag_path.width = 14.0
	drag_path.default_color = Color(1, 1, 1, 0.55)
	drag_path.add_point(Vector2.ZERO)
	drag_path.add_point(local_end)
	drag_progress_path.clear_points()
	drag_progress_path.width = 14.0
	drag_progress_path.default_color = SongItTheme.PURPLE_LIGHT
	drag_progress_path.add_point(Vector2.ZERO)
	drag_progress_path.add_point(Vector2.ZERO)
	drag_end_circle.position = local_end
	_draw_circle_line(drag_end_circle, DRAG_END_RADIUS, WHITE, 7.0)

func _update_drag_progress(progress: float) -> void:
	var local_end: Vector2 = drag_end_position - position
	drag_progress_path.clear_points()
	drag_progress_path.add_point(Vector2.ZERO)
	drag_progress_path.add_point(local_end * clampf(progress, 0.0, 1.0))

func _update_fill_circle(radius: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(CIRCLE_POINTS):
		var angle: float = TAU * float(i) / float(CIRCLE_POINTS)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	fill_circle.polygon = points
	if note_type == "hold":
		fill_circle.color = note_color.lightened(0.18)
	elif note_type == "double":
		fill_circle.color = note_color.lightened(0.10)
	else:
		fill_circle.color = note_color

func _apply_note_type_visuals() -> void:
	target_circle.visible = true
	fill_circle.visible = true
	hold_progress_circle.visible = note_type == "hold"
	hold_tail.visible = note_type == "hold"
	hold_tail_progress.visible = note_type == "hold"
	double_outer_ring.visible = note_type == "double"
	double_inner_ring.visible = note_type == "double"
	double_dot_a.visible = note_type == "double"
	double_dot_b.visible = note_type == "double"
	drag_path.visible = note_type == "drag"
	drag_progress_path.visible = note_type == "drag" and is_dragging
	drag_end_circle.visible = note_type == "drag"
	double_outer_ring.scale = Vector2.ONE
	double_inner_ring.scale = Vector2.ONE
	fill_circle.modulate = Color(1, 1, 1, 1)
	_setup_double_dots()
	match note_type:
		"hold":
			_draw_circle_line(target_circle, target_radius, WHITE, 8.0)
			fill_circle.color = note_color.lightened(0.18)
			fill_circle.modulate = Color(1, 1, 1, 0.75)
			_setup_hold_tail()
			_update_hold_progress(0.0)
		"double":
			_draw_circle_line(target_circle, target_radius, WHITE, 4.0)
			_draw_circle_line(double_outer_ring, target_radius + 12.0, WHITE, 3.0)
			_draw_circle_line(double_inner_ring, target_radius - 32.0, SongItTheme.PURPLE_LIGHT, 3.0)
			fill_circle.color = note_color
			double_outer_ring.modulate = Color(1, 1, 1, 0.55)
			double_inner_ring.modulate = Color(1, 1, 1, 0.75)
		"drag":
			_draw_circle_line(target_circle, target_radius, WHITE, 6.0)
			fill_circle.color = note_color.lightened(0.08)
			_setup_drag_visuals()
		_:
			_draw_circle_line(target_circle, target_radius, WHITE, 5.0)
			fill_circle.color = note_color

func _update_hold_progress(progress: float) -> void:
	var clamped_progress: float = clampf(progress, 0.0, 1.0)
	fill_circle.scale = Vector2.ONE * lerpf(1.0, 1.12, clamped_progress)
	_draw_arc_line(hold_progress_circle, target_radius + 18.0, SongItTheme.PURPLE_LIGHT, 9.0, clamped_progress)
	_update_hold_tail_progress(clamped_progress)

func _show_double_first_tap_feedback() -> void:
	double_inner_ring.default_color = WHITE
	double_dot_a.color = WHITE
	double_dot_a.modulate = Color(1, 1, 1, 0.45)
	double_dot_b.color = WHITE
	double_dot_b.modulate = Color(1, 1, 1, 1)
	if double_pulse_tween != null and double_pulse_tween.is_valid():
		double_pulse_tween.kill()
	fill_circle.scale = Vector2.ONE * 1.14
	fill_circle.modulate = Color(1, 1, 1, 0.72)
	double_outer_ring.scale = Vector2.ONE * 1.08
	double_inner_ring.scale = Vector2.ONE * 0.96
	double_dot_b.scale = Vector2.ONE * 1.35
	double_pulse_tween = create_tween()
	double_pulse_tween.set_parallel(true)
	double_pulse_tween.tween_property(fill_circle, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	double_pulse_tween.tween_property(fill_circle, "modulate", Color.WHITE, 0.16).set_ease(Tween.EASE_OUT)
	double_pulse_tween.tween_property(double_outer_ring, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	double_pulse_tween.tween_property(double_inner_ring, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	double_pulse_tween.tween_property(double_dot_b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
