extends RefCounted
class_name CoreScreens

# Presentation only. Existing screen scripts retain signals, state and actions.
static func base(screen: Control) -> void:
	screen.theme = SongItTheme.get_theme()
	screen.get_node("Background").color = SongItTheme.BACKGROUND
	SongItTheme.entrance(screen)

static func safe_margins(screen: Control) -> Vector2:
	if OS.get_name() != "Android":
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var pixels: Vector2 = DisplayServer.window_get_size()
	var logical: Vector2 = screen.get_viewport_rect().size
	var scale: float = minf(pixels.x / logical.x, pixels.y / logical.y)
	if scale <= 0.0 or safe.size == Vector2i.ZERO:
		return Vector2.ZERO
	# Convert cutouts after subtracting the project's existing letterbox margins.
	var origin: Vector2 = Vector2(DisplayServer.window_get_position()) + (pixels - logical * scale) * 0.5
	return Vector2(maxf(0, (safe.position.y - origin.y) / scale), maxf(0, (origin.y + logical.y * scale - safe.end.y) / scale))

static func scroll_content(screen: Control, content: VBoxContainer, top: float = 190, bottom: float = 180) -> ScrollContainer:
	var scroll = ScrollContainer.new()
	scroll.name = "ContentScroll"
	screen.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.reparent(scroll)
	content.custom_minimum_size = Vector2.ZERO
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_BEGIN
	content.add_theme_constant_override("separation", 24)
	var layout = func():
		var safe: Vector2 = safe_margins(screen)
		var width: float = minf(936, screen.size.x - 96)
		scroll.position = Vector2((screen.size.x - width) * 0.5, top + safe.x)
		scroll.size = Vector2(width, maxf(100, screen.size.y - top - bottom - safe.x - safe.y))
	screen.resized.connect(layout)
	layout.call()
	return scroll

static func chrome(screen: Control, root: Node, active: String) -> void:
	var top: PanelContainer = root.get_node("TopBar")
	var nav: PanelContainer = root.get_node("BottomNav")
	top.theme = SongItTheme.get_theme()
	nav.theme = SongItTheme.get_theme()
	top.offset_bottom = 152
	var top_style = SongItTheme.box(SongItTheme.BACKGROUND_ALT, 0, SongItTheme.BORDER, 24)
	top_style.content_margin_left = 48
	top_style.content_margin_right = 48
	top_style.set_border_width_all(0)
	top_style.border_width_bottom = 1
	top.add_theme_stylebox_override("panel", top_style)
	var row: HBoxContainer = top.get_node("HBoxContainer")
	row.add_theme_constant_override("separation", 24)
	var level: VBoxContainer = row.get_node("LevelBox")
	level.custom_minimum_size.x = 230
	level.add_theme_constant_override("separation", 5)
	SongItTheme.label(level.get_node("LevelLabel"), 28)
	SongItTheme.label(level.get_node("XpLabel"), 23, SongItTheme.SECONDARY)
	var progress = ProgressBar.new()
	progress.name = "LevelProgress"
	progress.custom_minimum_size = Vector2(0, 6)
	progress.show_percentage = false
	progress.max_value = 1
	progress.value = SaveManager.profile.get_current_level_progress() if SaveManager.profile != null else 0.0
	level.add_child(progress)
	# Chest rewards update existing labels, which also refresh this new XP view.
	level.get_node("XpLabel").item_rect_changed.connect(func():
		if is_instance_valid(progress) and SaveManager.profile != null:
			progress.value = SaveManager.profile.get_current_level_progress())
	var currency: HBoxContainer = row.get_node("SongersBox")
	currency.custom_minimum_size.x = 260
	if not currency.has_node("CurrencyIcon"):
		var currency_icon := SongItTheme.icon_view("system/coin.svg", 34, SongItTheme.PURPLE_LIGHT)
		currency_icon.name = "CurrencyIcon"
		currency.add_child(currency_icon)
		currency.move_child(currency_icon, 0)
	SongItTheme.label(currency.get_node("SongersLabel"), 28, SongItTheme.PURPLE_LIGHT)
	currency.get_node("SongersLabel").autowrap_mode = TextServer.AUTOWRAP_OFF
	var settings: Button = row.get_node("SettingsButton")
	SongItTheme.button(settings, false, 92)
	settings.custom_minimum_size.x = 92
	settings.size_flags_horizontal = Control.SIZE_SHRINK_END
	SongItTheme.button_icon(settings, "system/settings.svg", 38, true)
	settings.tooltip_text = "Ajustos"
	nav.offset_top = -150
	var safe_layout = func():
		var safe: Vector2 = safe_margins(screen)
		top.offset_top = safe.x
		top.offset_bottom = 152 + safe.x
		nav.offset_top = -150 - safe.y
		nav.offset_bottom = -safe.y
	screen.resized.connect(safe_layout)
	safe_layout.call()
	BottomNavStyle.apply(nav, active)

static func home(screen: Control) -> void:
	base(screen)
	chrome(screen, screen, "HomeNavButton")
	var content: VBoxContainer = screen.get_node("MainContent")
	var title: Label = content.get_node("LogoLabel")
	var slogan: Label = content.get_node("SloganLabel")
	var current: PanelContainer = content.get_node("CurrentSongCard")
	var actions: HBoxContainer = content.get_node("ActionButtons")
	var play: Button = screen.play_button
	var library: Button = screen.library_button
	var practice: Button = screen.practice_button
	var chest: PanelContainer = content.get_node("ChestPanel")
	scroll_content(screen, content)
	var brand = HBoxContainer.new()
	content.add_child(brand)
	content.move_child(brand, 0)
	var logo = SongItTheme.cover(SongItTheme.BRAND_MARK, 116)
	brand.add_child(logo)
	title.reparent(brand)
	SongItTheme.label(title, SongItTheme.DISPLAY)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	SongItTheme.label(slogan, 48, SongItTheme.SECONDARY)
	slogan.text = "La teva música.\nEl teu ritme.\nZero distraccions."
	play.reparent(content)
	content.move_child(play, 2)
	SongItTheme.button(play, true, 132)
	SongItTheme.button_icon(play, "system/play.svg", 42)
	play.text = "JUGAR"
	play.add_theme_font_size_override("font_size", 40)
	current.custom_minimum_size = Vector2(0, 200)
	current.add_theme_stylebox_override("panel", SongItTheme.box())
	var words: VBoxContainer = current.get_node("VBoxContainer")
	var current_row = HBoxContainer.new()
	current.add_child(current_row)
	current_row.add_child(SongItTheme.cover(SongItTheme.current_cover_path(), 128))
	words.reparent(current_row)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 8)
	SongItTheme.label(words.get_node("CurrentSongTitleLabel"), 24, SongItTheme.SECONDARY)
	SongItTheme.label(screen.current_song_name_label, 38)
	SongItTheme.label(screen.current_difficulty_label, 26, SongItTheme.PURPLE_LIGHT)
	content.move_child(current, 3)
	actions.custom_minimum_size = Vector2.ZERO
	practice.reparent(actions)
	SongItTheme.button(library)
	SongItTheme.button(practice)
	SongItTheme.button_icon(library, "navigation/music.svg", 34)
	SongItTheme.button_icon(practice, "system/tutorial.svg", 34)
	content.move_child(actions, 4)
	chest.custom_minimum_size = Vector2.ZERO
	chest.add_theme_stylebox_override("panel", SongItTheme.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0))
	var chest_box: VBoxContainer = chest.get_node("HBoxContainer/VBoxContainer")
	for node: Node in chest_box.get_children():
		if node is Label:
			SongItTheme.label(node, 26, SongItTheme.SECONDARY)
	SongItTheme.label(chest_box.get_node("ChestTitleLabel"), 34)
	SongItTheme.button(screen.open_chest_button, false, 96)
	SongItTheme.button_icon(screen.open_chest_button, "system/chest.svg", 32)
	screen.chest_icon.custom_minimum_size = Vector2(104, 104)
	screen.chest_icon.texture = SongItTheme.icon_texture("system/chest.svg")
	SongItTheme.tint_icon(screen.chest_icon, SongItTheme.SECONDARY)
	content.move_child(chest, 5)

static func library(screen: Control) -> void:
	base(screen)
	chrome(screen, screen.get_node("HubChrome"), "MusicNavButton")
	var content: VBoxContainer = screen.get_node("MainContent")
	var builtin_title: Label = content.get_node("BuiltinSongsPanel/BuiltinSongsBox/BuiltinSongsTitleLabel")
	var recent_title: Label = content.get_node("RecentSongsPanel/RecentSongsBox/RecentSongsTitleLabel")
	var panels: Array[Node] = [content.get_node("BuiltinSongsPanel"), content.get_node("RecentSongsPanel")]
	scroll_content(screen, content)
	SongItTheme.label(content.get_node("TitleLabel"), SongItTheme.H1)
	SongItTheme.label(screen.info_label, SongItTheme.BODY, SongItTheme.SECONDARY)
	screen.info_label.text = "La teva biblioteca"
	var actions = HBoxContainer.new()
	content.add_child(actions)
	screen.import_song_button.reparent(actions)
	screen.test_song_button.reparent(actions)
	SongItTheme.button(screen.import_song_button, true)
	SongItTheme.button(screen.test_song_button)
	SongItTheme.button_icon(screen.import_song_button, "system/import.svg", 34)
	SongItTheme.button_icon(screen.test_song_button, "system/play.svg", 34)
	screen.search_bar.theme = SongItTheme.get_theme()
	screen.search_bar.right_icon = SongItTheme.icon_texture("system/search.svg")
	screen.search_bar.add_theme_font_size_override("font_size", 30)
	screen.search_bar.add_theme_stylebox_override("normal", SongItTheme.box(SongItTheme.PANEL, 20, SongItTheme.BORDER, 24))
	screen.search_bar.add_theme_stylebox_override("focus", SongItTheme.box(SongItTheme.PANEL_LIGHT, 20, SongItTheme.PURPLE_LIGHT, 24))
	content.move_child(screen.search_bar, 2)
	content.move_child(actions, 3)
	screen.set_meta("library_actions", actions)
	recent_title.reparent(content)
	SongItTheme.label(recent_title, SongItTheme.H2)
	content.move_child(recent_title, 4)
	screen.set_meta("recent_title", recent_title)
	screen.recent_songs_container.reparent(content)
	content.move_child(screen.recent_songs_container, 5)
	builtin_title.reparent(content)
	builtin_title.text = "Cançons del joc · " + str(screen.get_meta("builtin_count", 0))
	screen.set_meta("builtin_count_label", builtin_title)
	SongItTheme.label(builtin_title, SongItTheme.H2)
	content.move_child(builtin_title, 6)
	screen.set_meta("builtin_title", builtin_title)
	screen.builtin_songs_container.reparent(content)
	content.move_child(screen.builtin_songs_container, 7)
	for panel: Node in panels:
		panel.queue_free()
	SongItTheme.button(screen.refresh_library_button)
	SongItTheme.button(screen.back_to_home_button)
	SongItTheme.button_icon(screen.refresh_library_button, "system/refresh.svg", 32)
	SongItTheme.button_icon(screen.back_to_home_button, "system/back.svg", 32)
	SongItTheme.label(screen.selected_song_info_label, 26, SongItTheme.SECONDARY)
	SongItTheme.label(screen.online_results.get_node("OnlineResultsTitleLabel"), SongItTheme.H2)
	SongItTheme.label(screen.online_results.get_node("RelatedResultsTitleLabel"), SongItTheme.H2, SongItTheme.SECONDARY)
	SongItTheme.label(screen.online_status_label, SongItTheme.BODY, SongItTheme.SECONDARY, true)

static func difficulty(screen: Control) -> void:
	base(screen)
	var content: VBoxContainer = screen.get_node("CenterContainer/VBoxContainer")
	scroll_content(screen, content, 90, 90)
	SongItTheme.label(content.get_node("TitleLabel"), SongItTheme.H1)
	content.get_node("TitleLabel").text = "Tria dificultat"
	SongItTheme.label(screen.song_label, 38)
	var song_row = HBoxContainer.new()
	content.add_child(song_row)
	content.move_child(song_row, 0)
	song_row.add_child(SongItTheme.cover(SongItTheme.current_cover_path(), 116))
	screen.song_label.reparent(song_row)
	screen.song_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	SongItTheme.label(content.get_node("InfoLabel"), 28, SongItTheme.SECONDARY)
	content.get_node("InfoLabel").text = GameState.selected_song_path.get_extension().to_upper()
	var buttons: Array[Button] = [screen.practice_button, screen.easy_button, screen.normal_button, screen.hard_button, screen.expert_button]
	var descriptions: Array[String] = ["Sense pressa", "Un ritme suau", "Troba el teu ritme", "Més intensitat", "El repte màxim"]
	for index: int in range(buttons.size()):
		var node: Button = buttons[index]
		SongItTheme.button(node, false, 150, true)
		var caption: String = node.text
		node.text = ""
		var row = HBoxContainer.new()
		node.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 32
		row.offset_right = -32
		row.offset_top = 22
		row.offset_bottom = -22
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words = VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 6)
		row.add_child(words)
		words.add_child(SongItTheme.text(caption, 36))
		words.add_child(SongItTheme.text(descriptions[index], 26, SongItTheme.SECONDARY))
		var marker := SongItTheme.icon_view("system/circle.svg", 40, SongItTheme.MUTED)
		marker.name = "SelectionMarker"
		marker.custom_minimum_size.x = 64
		marker.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.add_child(marker)
		node.set_meta("selection_marker", marker)
	var play = Button.new()
	play.name = "PlayButton"
	play.text = "Jugar"
	SongItTheme.button(play, true, 124)
	SongItTheme.button_icon(play, "system/play.svg", 38)
	content.add_child(play)
	play.pressed.connect(screen._on_play_pressed)
	content.move_child(play, content.get_child_count() - 2)
	SongItTheme.button(screen.back_button)
	SongItTheme.button_icon(screen.back_button, "system/back.svg", 34)
	update_difficulty(screen)

static func update_difficulty(screen: Control) -> void:
	var values: Array[String] = ["Practice", "Fàcil", "Normal", "Difícil", "Expert"]
	var buttons: Array[Button] = [screen.practice_button, screen.easy_button, screen.normal_button, screen.hard_button, screen.expert_button]
	for index: int in range(buttons.size()):
		var selected: bool = screen.selected_difficulty == values[index]
		buttons[index].add_theme_stylebox_override("normal", SongItTheme.box(SongItTheme.PANEL_LIGHT if selected else SongItTheme.PANEL, 22, SongItTheme.PURPLE if selected else SongItTheme.BORDER))
		var marker: TextureRect = buttons[index].get_meta("selection_marker")
		marker.texture = SongItTheme.icon_texture("system/check.svg" if selected else "system/circle.svg")
		SongItTheme.tint_icon(marker, SongItTheme.PURPLE_LIGHT if selected else SongItTheme.MUTED)

static func results(screen: Control) -> void:
	base(screen)
	var content: VBoxContainer = screen.get_node("CenterContainer/VBoxContainer")
	scroll_content(screen, content, 70, 70)
	for node: Node in content.get_children():
		if node is Label:
			SongItTheme.label(node, 28, SongItTheme.SECONDARY, true)
	SongItTheme.label(screen.title_label, 54, SongItTheme.WHITE, true)
	screen.title_label.text = "Cançó completada!" if GameState.song_completed else "Sense vides"
	var song = HBoxContainer.new()
	content.add_child(song)
	content.move_child(song, 1)
	song.add_child(SongItTheme.cover(SongItTheme.current_cover_path(), 100))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	song.add_child(words)
	words.add_child(SongItTheme.text(GameState.song_title, 34))
	words.add_child(SongItTheme.text(GameState.difficulty, 26, SongItTheme.SECONDARY))
	SongItTheme.label(screen.rank_label, 164, SongItTheme.PERFECT if GameState.rank == "S" else SongItTheme.PURPLE_LIGHT, true)
	screen.rank_label.text = GameState.rank
	screen.rank_label.pivot_offset = Vector2(468, 100)
	screen.rank_label.scale = Vector2.ONE * 0.85
	screen.rank_label.create_tween().tween_property(screen.rank_label, "scale", Vector2.ONE, 0.3)
	SongItTheme.label(screen.record_label, 28, SongItTheme.PERFECT, true)
	screen.record_label.visible = GameState.new_record
	var stats = HBoxContainer.new()
	content.add_child(stats)
	content.move_child(stats, 4)
	var stat_icons: Array[String] = ["results/score.svg", "results/accuracy.svg", "results/combo.svg"]
	var stat_labels: Array[Label] = [screen.score_label, screen.accuracy_label, screen.combo_label]
	for index: int in range(stat_labels.size()):
		var item: Label = stat_labels[index]
		var panel = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", SongItTheme.box())
		stats.add_child(panel)
		var stat_box := VBoxContainer.new()
		stat_box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(stat_box)
		var stat_icon := SongItTheme.icon_view(stat_icons[index], 42, SongItTheme.PURPLE_LIGHT)
		stat_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stat_box.add_child(stat_icon)
		item.reparent(stat_box)
		SongItTheme.label(item, 34, SongItTheme.WHITE, true)
		item.text = item.text.replace(": ", "\n")
	SongItTheme.label(screen.rewards_label, 36, SongItTheme.PURPLE_LIGHT, true)
	SongItTheme.button(screen.restart_button, true, 120)
	screen.restart_button.text = "Tornar a jugar"
	SongItTheme.button_icon(screen.restart_button, "system/restart.svg", 36)
	SongItTheme.button(screen.main_menu_button)
	screen.main_menu_button.text = "Inici"
	SongItTheme.button_icon(screen.main_menu_button, "navigation/home.svg", 34)
	var detail = GridContainer.new()
	detail.columns = 2
	detail.add_theme_constant_override("h_separation", 24)
	detail.add_theme_constant_override("v_separation", 12)
	content.add_child(detail)
	content.move_child(detail, content.get_child_count() - 3)
	for item: Label in [screen.total_songers_label, screen.level_label, screen.xp_label, screen.best_score_label, screen.previous_best_label, screen.pending_chests_label]:
		item.reparent(detail)
		SongItTheme.label(item, 26, SongItTheme.SECONDARY)
	if not screen.chest_won:
		screen.chest_reward_label.hide()
	screen.chest_reward_icon.texture = SongItTheme.icon_texture("system/chest.svg")
	SongItTheme.tint_icon(screen.chest_reward_icon, SongItTheme.PURPLE_LIGHT)
	content.move_child(screen.restart_button, content.get_child_count() - 1)
	content.move_child(screen.main_menu_button, content.get_child_count() - 1)

static func profile(screen: Control) -> void:
	base(screen)
	chrome(screen, screen.get_node("HubChrome"), "ProfileNavButton")
	var content: VBoxContainer = screen.get_node("MainContent")
	scroll_content(screen, content)
	SongItTheme.label(content.get_node("TitleLabel"), SongItTheme.H1)
	var avatar_panel: PanelContainer = content.get_node("AvatarPanel")
	avatar_panel.add_theme_stylebox_override("panel", SongItTheme.box(SongItTheme.PANEL_LIGHT, 22, SongItTheme.PURPLE, 18))
	var avatar_label: Label = avatar_panel.get_node("AvatarLabel")
	avatar_label.text = "Song it"
	SongItTheme.label(avatar_label, 34, SongItTheme.WHITE, true)
	SongItTheme.label(screen.level_label_big, 46, SongItTheme.PURPLE_LIGHT, true)
	var stat_labels: Array[Label] = [screen.total_songers_label, screen.total_xp_label, screen.games_played_label, screen.best_score_label, screen.best_combo_label, screen.best_accuracy_label, screen.song_records_count_label, screen.pending_chests_label, screen.opened_chests_label]
	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 18)
	stat_grid.add_theme_constant_override("v_separation", 18)
	content.add_child(stat_grid)
	content.move_child(stat_grid, 3)
	for label_node: Label in stat_labels:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", SongItTheme.box(SongItTheme.PANEL, 18, SongItTheme.BORDER, 20))
		stat_grid.add_child(panel)
		label_node.reparent(panel)
		SongItTheme.label(label_node, 26, SongItTheme.SECONDARY)
	SongItTheme.button(screen.reset_profile_button, false, 100)
	SongItTheme.button_icon(screen.reset_profile_button, "profile/reset.svg", 32)

static func settings(screen: Control) -> void:
	base(screen)
	chrome(screen, screen, "")
	var content: VBoxContainer = screen.get_node("MainContent")
	scroll_content(screen, content)
	SongItTheme.label(content.get_node("TitleLabel"), SongItTheme.H1)
	SongItTheme.label(content.get_node("InfoLabel"), 28, SongItTheme.SECONDARY)
	for panel_path: String in ["AudioOffsetPanel", "CalibrationPanel"]:
		var panel: PanelContainer = content.get_node(panel_path)
		panel.add_theme_stylebox_override("panel", SongItTheme.box())
		for child: Node in panel.find_children("*", "Label", true, false):
			SongItTheme.label(child, 27, SongItTheme.SECONDARY)
	for node: Button in [screen.minus_50_button, screen.minus_10_button, screen.reset_button, screen.plus_10_button, screen.plus_50_button]:
		SongItTheme.button(node, false, 86)
	SongItTheme.button(screen.start_calibration_button, true, 100)
	SongItTheme.button_icon(screen.start_calibration_button, "system/play.svg", 30)
	SongItTheme.button(screen.apply_calibration_button, false, 100)
	SongItTheme.button_icon(screen.apply_calibration_button, "system/check.svg", 30)
	SongItTheme.button(screen.repeat_tutorial_button, false, 100)
	SongItTheme.button_icon(screen.repeat_tutorial_button, "system/tutorial.svg", 32)
	SongItTheme.button_icon(screen.settings_button, "system/settings.svg", 38, true)

static func shop(screen: Control) -> void:
	base(screen)
	chrome(screen, screen.get_node("HubChrome"), "ShopNavButton")
	var content: VBoxContainer = screen.get_node("MainContent")
	scroll_content(screen, content)
	var mark := SongItTheme.icon_view("navigation/shop.svg", 112, SongItTheme.PURPLE_LIGHT)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(mark)
	content.move_child(mark, 0)
	SongItTheme.label(content.get_node("TitleLabel"), SongItTheme.H1, SongItTheme.WHITE, true)
	SongItTheme.label(content.get_node("ComingSoonLabel"), 42, SongItTheme.PURPLE_LIGHT, true)
	SongItTheme.label(content.get_node("InfoLabel"), 30, SongItTheme.SECONDARY, true)
	SongItTheme.label(content.get_node("OptionalSmallLabel"), 25, SongItTheme.MUTED, true)

static func tutorial(screen: Control) -> void:
	base(screen)
	var header: VBoxContainer = screen.get_node("Header")
	SongItTheme.label(header.get_node("TitleLabel"), 52, SongItTheme.WHITE, true)
	SongItTheme.label(header.get_node("StepLabel"), 27, SongItTheme.PURPLE_LIGHT, true)
	var panel: PanelContainer = screen.get_node("InstructionPanel")
	panel.add_theme_stylebox_override("panel", SongItTheme.box())
	for child: Node in panel.find_children("*", "Label", true, false):
		SongItTheme.label(child, 29, SongItTheme.SECONDARY, true)
	SongItTheme.button(screen.pause_demo_button, false, 82)
	SongItTheme.button_icon(screen.pause_demo_button, "system/pause.svg", 30, true)
	SongItTheme.button(screen.action_button, true, 112)
	SongItTheme.button_icon(screen.action_button, "system/play.svg", 34)
	SongItTheme.button(screen.skip_button, false, 92)
	SongItTheme.button_icon(screen.skip_button, "system/chevron_right.svg", 30)

static func gameplay(screen: Control) -> void:
	# The playable area and all note coordinates remain entirely unchanged.
	screen.get_node("Background").color = SongItTheme.BACKGROUND
	var ui: CanvasLayer = screen.get_node("UI")
	var top: Control = ui.get_node("TopBar")
	top.offset_left = 48
	top.offset_right = -48
	top.offset_top = 38
	top.offset_bottom = 180
	var pause: Button = screen.pause_button
	SongItTheme.button(pause, false, 96)
	SongItTheme.button_icon(pause, "system/pause.svg", 36, true)
	pause.tooltip_text = "Pausa"
	pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	pause.position = Vector2(48, 40)
	pause.size = Vector2(96, 96)
	var score: Label = screen.score_label
	SongItTheme.label(score, 40)
	score.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	score.offset_left = -290
	score.offset_top = 0
	score.offset_right = 0
	score.offset_bottom = 110
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var combo: Label = screen.combo_label
	SongItTheme.label(combo, 34, SongItTheme.WHITE, true)
	combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	combo.offset_left = -200
	combo.offset_right = 200
	combo.offset_top = 0
	combo.offset_bottom = 110
	var lives: Label = screen.lives_label
	SongItTheme.label(lives, 26, SongItTheme.SECONDARY)
	lives.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lives.offset_left = 0
	lives.offset_top = 112
	lives.offset_right = 280
	lives.offset_bottom = 152
	SongItTheme.label(screen.feedback_label, 48, SongItTheme.WHITE, true)
	screen.feedback_label.offset_top = 190
	screen.feedback_label.offset_bottom = 260
	var info: Label = screen.song_info_label
	SongItTheme.label(info, 28, SongItTheme.SECONDARY)
	info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	info.offset_left = 154
	info.offset_right = -48
	info.offset_top = -136
	info.offset_bottom = -48
	var artwork = SongItTheme.cover(SongItTheme.current_cover_path(), 72)
	ui.add_child(artwork)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	artwork.offset_left = 48
	artwork.offset_right = 120
	artwork.offset_top = -138
	artwork.offset_bottom = -66
	screen.progress_bar.theme = SongItTheme.get_theme()
	screen.progress_bar.remove_theme_stylebox_override("background")
	screen.progress_bar.remove_theme_stylebox_override("fill")
	var panel: PanelContainer = ui.get_node("PauseOverlay/CenterContainer/PanelContainer")
	panel.theme = SongItTheme.get_theme()
	panel.add_theme_stylebox_override("panel", SongItTheme.box())
	for node: Node in panel.get_node("VBoxContainer").get_children():
		if node is Button:
			SongItTheme.button(node, node.name == "ResumeButton")
			match node.name:
				"ResumeButton": SongItTheme.button_icon(node, "system/resume.svg", 32)
				"RestartButton": SongItTheme.button_icon(node, "system/restart.svg", 32)
				"ExitToMenuButton": SongItTheme.button_icon(node, "system/back.svg", 32)
		elif node is Label:
			SongItTheme.label(node, 64, SongItTheme.WHITE, true)
