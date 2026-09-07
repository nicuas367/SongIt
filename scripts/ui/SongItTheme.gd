extends RefCounted
class_name SongItTheme

const BACKGROUND = Color("#08090F")
const BACKGROUND_ALT = Color("#0D0E17")
const PANEL = Color("#131522")
const PANEL_LIGHT = Color("#1A1D2B")
const BORDER = Color("#2A2D40")
const PURPLE = Color("#7A35FF")
const PURPLE_LIGHT = Color("#9B6BFF")
const PURPLE_BRIGHT = Color("#A855FF")
const WHITE = Color("#F8F7FF")
const SECONDARY = Color("#A8AEC2")
const MUTED = Color("#6F7487")
const PERFECT = Color("#FFD447")
const GOOD = Color("#59D98E")
const MISS = Color("#FF5A7A")
const ICON_ROOT = "res://assets/icons/"
const BRAND_MARK = "res://assets/brand/song_it_mark.svg"
# Logical sizes in the existing 1080-wide canvas, not physical device pixels.
const DISPLAY = 88
const H1 = 64
const H2 = 42
const BODY = 32
const SMALL = 26
static var _theme: Theme
static var _icon_shader: Shader
static var _cover_shader: Shader

static func icon_texture(path: String) -> Texture2D:
	var full_path: String = path if path.begins_with("res://") else ICON_ROOT + path
	return load(full_path) as Texture2D if ResourceLoader.exists(full_path, "Texture2D") else null

static func icon_view(path: String, side: float = 48.0, color: Color = WHITE) -> TextureRect:
	var node := TextureRect.new()
	node.texture = icon_texture(path)
	node.custom_minimum_size = Vector2(side, side)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint_icon(node, color)
	return node

static func button_icon(node: Button, path: String, width: int = 34, icon_only: bool = false) -> void:
	node.icon = icon_texture(path)
	node.expand_icon = true
	node.add_theme_constant_override("icon_max_width", width)
	node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if icon_only else HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "focus"]:
		node.add_theme_color_override("icon_" + state + "_color", WHITE)
	node.add_theme_color_override("icon_disabled_color", MUTED)
	if icon_only:
		node.text = ""

static func tint_icon(node: TextureRect, color: Color = PURPLE_LIGHT) -> void:
	if _icon_shader == null:
		_icon_shader = Shader.new()
		_icon_shader.code = "shader_type canvas_item; uniform vec4 tint : source_color = vec4(1.0); void fragment() { COLOR = vec4(tint.rgb, tint.a * texture(TEXTURE, UV).a); }"
	var material = ShaderMaterial.new()
	material.shader = _icon_shader
	material.set_shader_parameter("tint", color)
	node.material = material

static func box(color: Color = PANEL, radius: int = 22, border: Color = BORDER, padding: int = 28) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font_size = BODY
	_theme.set_color("font_color", "Label", WHITE)
	_theme.set_color("font_color", "Button", WHITE)
	_theme.set_color("font_hover_color", "Button", WHITE)
	_theme.set_color("font_pressed_color", "Button", WHITE)
	_theme.set_color("font_disabled_color", "Button", MUTED)
	_theme.set_stylebox("panel", "PanelContainer", box())
	_theme.set_stylebox("normal", "Button", box())
	_theme.set_stylebox("hover", "Button", box(PANEL_LIGHT, 22, PURPLE_LIGHT))
	_theme.set_stylebox("pressed", "Button", box(PANEL_LIGHT, 22, PURPLE))
	_theme.set_stylebox("disabled", "Button", box(BACKGROUND_ALT))
	var focus = box(Color.TRANSPARENT, 22, PURPLE_LIGHT, 0)
	focus.set_border_width_all(3)
	_theme.set_stylebox("focus", "Button", focus)
	_theme.set_stylebox("background", "ProgressBar", box(PANEL_LIGHT, 5, PANEL_LIGHT, 0))
	_theme.set_stylebox("fill", "ProgressBar", box(PURPLE, 5, PURPLE, 0))
	_theme.set_constant("separation", "VBoxContainer", 22)
	_theme.set_constant("separation", "HBoxContainer", 20)
	return _theme

static func label(node: Label, font_size: int = BODY, color: Color = WHITE, centered: bool = false) -> void:
	node.theme = get_theme()
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func text(value: String, font_size: int = BODY, color: Color = WHITE) -> Label:
	var node = Label.new()
	node.text = value
	label(node, font_size, color)
	return node

static func button(node: Button, primary: bool = false, height: float = 108.0, card: bool = false) -> void:
	node.theme = get_theme()
	for key: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		node.remove_theme_stylebox_override(key)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		node.remove_theme_color_override(key)
	node.add_theme_font_size_override("font_size", BODY)
	node.custom_minimum_size = Vector2(0, height)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		node.add_theme_stylebox_override("normal", box(PURPLE, 22, PURPLE))
		node.add_theme_stylebox_override("hover", box(PURPLE_LIGHT, 22, PURPLE_LIGHT))
		node.add_theme_stylebox_override("pressed", box(PURPLE_BRIGHT, 22, PURPLE_BRIGHT))
	if not node.has_meta("ui_press_feedback"):
		node.set_meta("ui_press_feedback", true)
		node.button_down.connect(_press.bind(node, 0.985 if card else 0.97))
		node.button_up.connect(_press.bind(node, 1.0))
		node.mouse_exited.connect(_press.bind(node, 1.0))

static func _press(node: Control, amount: float) -> void:
	var old: Tween = node.get_meta("ui_tween") as Tween if node.has_meta("ui_tween") else null
	if old != null and old.is_valid():
		old.kill()
	node.pivot_offset = node.size * 0.5
	var tween = node.create_tween()
	node.set_meta("ui_tween", tween)
	tween.tween_property(node, "scale", Vector2.ONE * amount, 0.12)

static func entrance(node: Control) -> void:
	node.modulate.a = 0.0
	node.create_tween().tween_property(node, "modulate:a", 1.0, 0.18)

static func cover(path: String = "", side: float = 112.0) -> TextureRect:
	var node = TextureRect.new()
	node.custom_minimum_size = Vector2(side, side)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture: Texture2D = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	elif not path.is_empty() and FileAccess.file_exists(path):
		var image = Image.load_from_file(path)
		if image != null:
			texture = ImageTexture.create_from_image(image)
	node.texture = texture if texture != null else icon_texture("music/song.svg")
	if texture == null:
		tint_icon(node)
	else:
		if _cover_shader == null:
			_cover_shader = Shader.new()
			_cover_shader.code = "shader_type canvas_item; void fragment() { vec4 c = texture(TEXTURE, UV); vec2 d = max(abs(UV - vec2(0.5)) - vec2(0.38), vec2(0.0)); c.a *= 1.0 - smoothstep(0.115, 0.125, length(d)); COLOR = c; }"
		var material = ShaderMaterial.new()
		material.shader = _cover_shader
		node.material = material
	return node

static func current_cover_path() -> String:
	if SaveManager.profile != null:
		for song: Dictionary in SaveManager.profile.recent_songs:
			if str(song.get("path", "")) == GameState.selected_song_path:
				return str(song.get("cover_path", ""))
	return ""

static func song_button(data: Dictionary, callback: Callable) -> Button:
	var node = Button.new()
	button(node, false, 136, true)
	node.tooltip_text = str(data.get("title", ""))
	node.pressed.connect(callback)
	var row = HBoxContainer.new()
	node.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_right = -22
	row.offset_top = 14
	row.offset_bottom = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cover(str(data.get("cover_path", "")), 94))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 6)
	row.add_child(words)
	var title = text(str(data.get("title", "Cançó")), 30)
	words.add_child(title)
	var path: String = str(data.get("path", ""))
	words.add_child(text(path.get_extension().to_upper(), 22, SECONDARY))
	var badge = text("Song it" if path.begins_with("res://") else "Local", 22, PURPLE_LIGHT)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(badge)
	var arrow := icon_view("system/chevron_right.svg", 34, SECONDARY)
	arrow.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(arrow)
	# Long filenames wrap and grow the row instead of disappearing behind an ellipsis.
	row.minimum_size_changed.connect(func(): node.custom_minimum_size.y = maxf(136, row.get_combined_minimum_size().y + 28))
	return node
