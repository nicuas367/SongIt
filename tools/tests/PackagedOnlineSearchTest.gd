extends SceneTree

var received := false
var failed_code := ""
var results: Array = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var service := root.get_node("OnlineMusicService")
	service.search_completed.connect(_completed)
	service.search_failed.connect(_failed)
	service.search("Blinding Lights", 20)
	var deadline := Time.get_ticks_msec() + 20000
	while not received and failed_code.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not failed_code.is_empty():
		push_error("Packaged online search failed: " + failed_code)
		quit(1)
		return
	if not received or results.is_empty():
		push_error("Packaged online search returned no results")
		quit(1)
		return
	var first: Variant = results[0]
	if str(first.title).to_lower() != "blinding lights" or not str(first.get_display_artist()).to_lower().contains("the weeknd"):
		push_error("Packaged ranking mismatch: %s - %s" % [first.title, first.get_display_artist()])
		quit(1)
		return
	print("PACKAGED_ONLINE_SEARCH_TEST: PASS; #1 ", first.title, " — ", first.get_display_artist())
	quit(0)

func _completed(_query: String, value: Array) -> void:
	results = value
	received = true

func _failed(_query: String, code: String) -> void:
	failed_code = code
