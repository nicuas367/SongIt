extends Node

var failures: int = 0
const TABS = ["ShopNavButton", "MusicNavButton", "HomeNavButton", "FriendsNavButton", "ProfileNavButton"]

func _ready() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BOTTOM NAV TEST: " + message)

func settle() -> void:
	for frame: int in range(4):
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout

func nav_for(screen: Node) -> PanelContainer:
	return screen.get_node("BottomNav") if screen.has_node("BottomNav") else screen.get_node("HubChrome/BottomNav")

func move_pointer(position: Vector2) -> void:
	var motion = InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	get_viewport().push_input(motion, true)

func click(button: Button) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	move_pointer(point)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var event = InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	move_pointer(Vector2(2, 300))
	await settle()

func run() -> void:
	if not OS.get_user_data_dir().ends_with("SongItAnalysisTests"):
		push_error("Bottom nav tests require isolated saves")
		get_tree().quit(2)
		return
	SaveManager.profile = PlayerProfile.create_default_profile()
	SaveManager.profile.tutorial_completed = true
	DirAccess.make_dir_recursive_absolute("res://builds/ui-v2/bottom-nav")
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await settle()
	for resolution: Vector2i in [Vector2i(720, 1280), Vector2i(1080, 1920), Vector2i(1080, 2400), Vector2i(1280, 900)]:
		get_window().size = resolution
		move_pointer(Vector2(2, 300))
		await settle()
		for destination: Array in [["MainMenu", "HomeNavButton"], ["SongLibrary", "MusicNavButton"], ["Profile", "ProfileNavButton"], ["Shop", "ShopNavButton"]]:
			await click(nav_for(main.current_screen).get_node("HBoxContainer/" + destination[1]))
			check(str(main.current_screen.name) == destination[0], "Navigation to " + destination[0])
			var nav: PanelContainer = nav_for(main.current_screen)
			validate(nav, destination[1])
			var previous: Node = main.current_screen
			await click(nav.get_node("HBoxContainer/FriendsNavButton"))
			check(main.current_screen == previous, "Disabled Friends navigated")
			var shot: Image = get_viewport().get_texture().get_image()
			check(not shot.is_empty(), "Blank screenshot")
			var prefix: String = "res://builds/ui-v2/bottom-nav/%s-%sx%s" % [destination[0], resolution.x, resolution.y]
			check(shot.save_png(prefix + ".png") == OK, "Save screenshot")
			var scale: Vector2 = Vector2(shot.get_size()) / get_viewport().get_visible_rect().size
			var rect: Rect2 = nav.get_global_rect()
			shot.get_region(Rect2i(rect.position * scale, rect.size * scale)).save_png(prefix + "-bar.png")
			validate_pixels(shot, nav.get_node("HBoxContainer/" + destination[1]), scale)
			print("BOTTOM NAV: ", destination[0], " window=", get_window().size, " canvas=", get_viewport().get_visible_rect().size, " PASS so far=", failures == 0)
	main.queue_free()
	await settle()
	print("BOTTOM_NAV_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func validate(nav: PanelContainer, active: String) -> void:
	var row: HBoxContainer = nav.get_node("HBoxContainer")
	check(row.get_child_count() == 5, "Tab count")
	var last: Button = null
	for index: int in range(row.get_child_count()):
		var button: Button = row.get_child(index)
		check(str(button.name) == TABS[index], "Tab order")
		check(button.disabled == (button.name == "FriendsNavButton"), "Availability " + str(button.name))
		check(nav.get_global_rect().encloses(button.get_global_rect()), "Tab outside bar")
		check(button.size.y >= nav.size.y * 0.8, "Active area too short")
		check(button.size.x >= (nav.size.x / 5.0) * 0.9, "Active area too narrow")
		if last != null:
			check(not last.get_global_rect().intersects(button.get_global_rect()), "Tab overlap")
		last = button
		var icon: TextureRect = button.get_node("Icon")
		var label: Label = button.get_node("Label")
		check(button.get_global_rect().encloses(icon.get_global_rect()), "Icon outside tab")
		check(button.get_global_rect().encloses(label.get_global_rect()), "Label outside tab")
		check(not icon.get_global_rect().intersects(label.get_global_rect()), "Icon/text overlap")
		check(label.size.y >= label.get_minimum_size().y and label.size.x >= label.get_minimum_size().x, "Clipped label")
		check(is_equal_approx(icon.get_global_rect().get_center().x, button.get_global_rect().get_center().x), "Icon alignment")
		var normal: StyleBoxFlat = button.get_theme_stylebox("normal")
		if button.name == active:
			check(normal.bg_color.is_equal_approx(SongItTheme.PURPLE), "Active purple fill")
			check(normal.corner_radius_top_left == 20, "Active radius")
			check(label.get_theme_color("font_color").is_equal_approx(Color.WHITE), "Active white text")
			check(icon.material.get_shader_parameter("tint").is_equal_approx(Color.WHITE), "Active white icon")
			for state: String in ["hover", "pressed"]:
				var style: StyleBoxFlat = button.get_theme_stylebox(state)
				check(style.bg_color.a == 1 and style.bg_color.b > style.bg_color.g, "Active fill lost on " + state)
		else:
			check(normal.bg_color.a == 0, "Inactive filled tab")
			var expected: Color = SongItTheme.MUTED.darkened(0.25) if button.disabled else SongItTheme.SECONDARY
			check(label.get_theme_color("font_color").is_equal_approx(expected), "Inactive/disabled text")
			check(icon.material.get_shader_parameter("tint").is_equal_approx(expected), "Inactive/disabled icon")

func validate_pixels(shot: Image, button: Button, scale: Vector2) -> void:
	var rect: Rect2 = button.get_global_rect()
	var purple_samples: int = 0
	var white_samples: int = 0
	for y: int in range(10, int(rect.size.y) - 10, 2):
		for x: int in range(10, int(rect.size.x) - 10, 2):
			var point: Vector2i = Vector2i((rect.position + Vector2(x, y)) * scale)
			var pixel: Color = shot.get_pixelv(point)
			if pixel.b > 0.9 and pixel.r > 0.4 and pixel.g < 0.4:
				purple_samples += 1
			if pixel.r > 0.9 and pixel.g > 0.9 and pixel.b > 0.9:
				white_samples += 1
	var samples: float = ceilf((rect.size.x - 20) / 2) * ceilf((rect.size.y - 20) / 2)
	check(float(purple_samples) / samples > 0.7, "Full purple tab not visible in rendered pixels")
	check(white_samples > 10, "White icon/text missing in rendered pixels")
