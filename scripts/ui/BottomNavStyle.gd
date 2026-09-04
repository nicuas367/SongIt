extends PanelContainer
class_name BottomNavStyle

func _ready() -> void:
	# Legacy screens select their tab in the parent's _ready(). Restyle afterwards.
	call_deferred("_polish_existing_selection")

func _polish_existing_selection() -> void:
	if has_meta("bottom_nav_styled"):
		return
	var active: String = ""
	for button: Button in $HBoxContainer.get_children():
		var style: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
		if style != null and style.bg_color.is_equal_approx(SongItTheme.PURPLE):
			active = str(button.name)
	apply(self, active)

static func apply(nav: PanelContainer, active: String) -> void:
	nav.set_meta("bottom_nav_styled", true)
	nav.theme = SongItTheme.get_theme()
	var panel = SongItTheme.box(SongItTheme.BACKGROUND_ALT, 0, SongItTheme.BORDER, 12)
	panel.set_border_width_all(0)
	panel.border_width_top = 1
	nav.add_theme_stylebox_override("panel", panel)
	var row: HBoxContainer = nav.get_node("HBoxContainer")
	row.add_theme_constant_override("separation", 8)
	for button: Button in row.get_children():
		var selected: bool = button.name == active and not button.disabled
		button.theme = SongItTheme.get_theme()
		button.custom_minimum_size = Vector2(0, 120)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var normal = _fill(SongItTheme.PURPLE if selected else Color.TRANSPARENT)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", _fill(Color("#8A4EFF") if selected else Color(1, 1, 1, 0.04)))
		button.add_theme_stylebox_override("pressed", _fill(Color("#6D2CE5") if selected else Color(1, 1, 1, 0.07)))
		button.add_theme_stylebox_override("disabled", _fill(Color.TRANSPARENT))
		var focus = _fill(Color.TRANSPARENT)
		focus.set_border_width_all(2)
		focus.border_color = SongItTheme.PURPLE_LIGHT
		button.add_theme_stylebox_override("focus", focus)
		var tint: Color = Color.WHITE if selected else SongItTheme.SECONDARY
		if button.disabled:
			tint = SongItTheme.MUTED.darkened(0.25)
		var icon: TextureRect = button.get_node("Icon")
		SongItTheme.tint_icon(icon, tint)
		icon.modulate = Color.WHITE
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		var side: float = 60 if button.name == "HomeNavButton" else 50
		icon.offset_left = -side / 2
		icon.offset_right = side / 2
		icon.offset_top = 12
		icon.offset_bottom = 12 + side
		var caption: Label = button.get_node("Label")
		SongItTheme.label(caption, 24, tint, true)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_left = 8
		caption.offset_right = -8
		caption.offset_top = -39
		caption.offset_bottom = -6
		if selected:
			var transition: Tween = button.create_tween().set_parallel(true)
			for state: String in ["normal", "hover", "pressed"]:
				var fill: StyleBoxFlat = button.get_theme_stylebox(state)
				fill.bg_color.a = 0.65
				transition.tween_property(fill, "bg_color:a", 1.0, 0.14)

static func _fill(color: Color) -> StyleBoxFlat:
	var style = SongItTheme.box(color, 20, Color.TRANSPARENT, 12)
	style.set_border_width_all(0)
	return style
