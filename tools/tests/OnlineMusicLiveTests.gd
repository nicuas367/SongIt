extends Node

var failures: int = 0
var received: bool = false
var failed_code: String = ""
var received_results: Array[OnlineTrack] = []

func _ready() -> void:
	OnlineMusicService.search_completed.connect(_completed)
	OnlineMusicService.search_failed.connect(_failed)
	call_deferred("run")

func run() -> void:
	for item: Array in [["Blinding Lights", true], ["The Weeknd", true], ["zzzzsongit987654", false]]:
		received = false
		failed_code = ""
		received_results.clear()
		OnlineMusicService.search(item[0], 20)
		var deadline := Time.get_ticks_msec() + 20000
		while not received and failed_code.is_empty() and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		check(failed_code.is_empty(), "%s failed: %s" % [item[0], failed_code])
		check(received, item[0] + " timed out")
		check((not received_results.is_empty()) == bool(item[1]), item[0] + " result expectation")
		print("LIVE SEARCH: ", item[0], " results=", received_results.size())
	OnlineMusicService.set_network_enabled(false)
	received = false
	failed_code = ""
	OnlineMusicService.search("offline test")
	for frame: int in range(3): await get_tree().process_frame
	check(failed_code == "offline", "Offline classification")
	print("ONLINE_MUSIC_LIVE_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func _completed(_query: String, results: Array[OnlineTrack]) -> void:
	received_results = results
	received = true

func _failed(_query: String, code: String) -> void:
	failed_code = code

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ONLINE LIVE TEST: " + message)
