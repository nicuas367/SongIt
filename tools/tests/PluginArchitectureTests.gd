extends Node

class TestPlugin extends SongPlugin:
	func _init(plugin_id: String, plugin_abilities: Array[int]) -> void:
		id = plugin_id
		name = plugin_id
		abilities = plugin_abilities

var failures := 0

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	var manager := SongPluginManager.new()
	var primary := TestPlugin.new("primary", [SongPluginManager.PluginAbility.METADATA, SongPluginManager.PluginAbility.AUTHENTICATION])
	var fallback := TestPlugin.new("fallback", [SongPluginManager.PluginAbility.METADATA, SongPluginManager.PluginAbility.SCROBBLING])
	var audio := TestPlugin.new("audio", [SongPluginManager.PluginAbility.AUDIO_SOURCE])
	check(manager.register_plugin(primary), "Primary registration")
	check(manager.register_plugin(fallback), "Fallback registration")
	check(manager.register_plugin(audio), "Audio registration")
	check(manager.get_plugins_with_ability(SongPluginManager.PluginAbility.METADATA).size() == 2, "Metadata ability")
	check(manager.get_plugins_with_ability(SongPluginManager.PluginAbility.AUDIO_SOURCE).size() == 1, "Audio ability")
	check(manager.get_plugins_with_ability(SongPluginManager.PluginAbility.AUTHENTICATION).size() == 1, "Authentication ability")
	check(manager.get_plugins_with_ability(SongPluginManager.PluginAbility.SCROBBLING).size() == 1, "Scrobbling ability")
	check(manager.set_default_plugin(SongPluginManager.PluginAbility.METADATA, "fallback"), "Set default")
	check(manager.get_default_plugin(SongPluginManager.PluginAbility.METADATA).id == "fallback", "Read default")
	manager.set_fallback_order(SongPluginManager.PluginAbility.METADATA, ["fallback", "primary"])
	check(manager.get_plugins_with_ability(SongPluginManager.PluginAbility.METADATA)[0].id == "fallback", "Fallback ordering")
	check(manager.set_plugin_enabled("fallback", false), "Disable plugin")
	check(manager.get_default_plugin(SongPluginManager.PluginAbility.METADATA).id == "primary", "Disabled default fallback")
	check(manager.set_plugin_enabled("fallback", true), "Enable plugin")
	manager.report_failure("fallback", "timeout")
	check(manager.get_plugin_health("fallback") == SongPluginManager.HealthState.DEGRADED, "Degraded health")
	manager.report_failure("fallback", "timeout")
	manager.report_failure("fallback", "timeout")
	check(manager.get_plugin_health("fallback") == SongPluginManager.HealthState.UNAVAILABLE, "Unavailable health")
	manager.report_success("fallback")
	check(manager.get_plugin_health("fallback") == SongPluginManager.HealthState.HEALTHY, "Health recovery")
	check(manager.get_versions().get("primary") == "1.0.0", "Plugin versions")
	print("PLUGIN_ARCHITECTURE_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PLUGIN TEST: " + message)
