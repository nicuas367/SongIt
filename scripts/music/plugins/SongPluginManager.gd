class_name SongPluginManager
extends RefCounted

signal plugin_registered(plugin_id: String)
signal plugin_state_changed(plugin_id: String)

enum PluginAbility { METADATA, AUDIO_SOURCE, AUTHENTICATION, SCROBBLING }
enum HealthState { HEALTHY, DEGRADED, UNAVAILABLE }

var _plugins: Dictionary = {}
var _defaults: Dictionary = {}
var _fallback_order: Dictionary = {}
var _health: Dictionary = {}
var _errors: Dictionary = {}
var _failure_counts: Dictionary = {}

func register_plugin(plugin: SongPlugin, context: Variant = null) -> bool:
	if plugin == null:
		return false
	var plugin_id := _plugin_id(plugin)
	if plugin_id.is_empty():
		return false
	if _plugins.has(plugin_id):
		unregister_plugin(plugin_id)
	plugin.id = plugin_id
	_plugins[plugin_id] = plugin
	var initialized_ok := plugin.initialize(context)
	_health[plugin_id] = HealthState.HEALTHY if initialized_ok and plugin.is_available() else HealthState.UNAVAILABLE
	_errors[plugin_id] = "" if initialized_ok else "initialization_failed"
	_failure_counts[plugin_id] = 0
	for ability: int in plugin.abilities:
		var order: Array = _fallback_order.get(ability, [])
		if not order.has(plugin_id):
			order.append(plugin_id)
		_fallback_order[ability] = order
		if not _defaults.has(ability):
			_defaults[ability] = plugin_id
	plugin_registered.emit(plugin_id)
	return initialized_ok

func unregister_plugin(plugin_id: String) -> void:
	if not _plugins.has(plugin_id):
		return
	var plugin: SongPlugin = _plugins[plugin_id]
	plugin.shutdown()
	_plugins.erase(plugin_id)
	_health.erase(plugin_id)
	_errors.erase(plugin_id)
	_failure_counts.erase(plugin_id)
	for ability: Variant in _fallback_order.keys():
		var order: Array = _fallback_order[ability]
		order.erase(plugin_id)
		_fallback_order[ability] = order
		if str(_defaults.get(ability, "")) == plugin_id:
			if order.is_empty():
				_defaults.erase(ability)
			else:
				_defaults[ability] = str(order[0])

func clear_plugins_with_ability(ability: int) -> void:
	var ids: Array[String] = []
	for plugin: SongPlugin in get_plugins_with_ability(ability, true):
		ids.append(plugin.id)
	for plugin_id: String in ids:
		unregister_plugin(plugin_id)

func get_plugins_with_ability(ability: int, include_disabled: bool = false) -> Array[SongPlugin]:
	var result: Array[SongPlugin] = []
	var seen: Dictionary = {}
	for plugin_id: Variant in _fallback_order.get(ability, []):
		if _plugins.has(plugin_id):
			var plugin: SongPlugin = _plugins[plugin_id]
			if plugin.supports(ability) and (include_disabled or plugin.enabled):
				result.append(plugin)
				seen[plugin_id] = true
	for plugin_id: Variant in _plugins:
		var plugin: SongPlugin = _plugins[plugin_id]
		if not seen.has(plugin_id) and plugin.supports(ability) and (include_disabled or plugin.enabled):
			result.append(plugin)
	return result

func get_default_plugin(ability: int) -> SongPlugin:
	var plugin_id := str(_defaults.get(ability, ""))
	if _plugins.has(plugin_id):
		var plugin: SongPlugin = _plugins[plugin_id]
		if plugin.enabled and plugin.supports(ability):
			return plugin
	for fallback: SongPlugin in get_plugins_with_ability(ability):
		return fallback
	return null

func set_default_plugin(ability: int, plugin_id: String) -> bool:
	if not _plugins.has(plugin_id):
		return false
	var plugin: SongPlugin = _plugins[plugin_id]
	if not plugin.supports(ability):
		return false
	_defaults[ability] = plugin_id
	var order: Array = _fallback_order.get(ability, [])
	order.erase(plugin_id)
	order.push_front(plugin_id)
	_fallback_order[ability] = order
	plugin_state_changed.emit(plugin_id)
	return true

func set_fallback_order(ability: int, plugin_ids: Array[String]) -> void:
	var valid: Array[String] = []
	for plugin_id: String in plugin_ids:
		if _plugins.has(plugin_id) and (_plugins[plugin_id] as SongPlugin).supports(ability) and not valid.has(plugin_id):
			valid.append(plugin_id)
	for plugin: SongPlugin in get_plugins_with_ability(ability, true):
		if not valid.has(plugin.id):
			valid.append(plugin.id)
	_fallback_order[ability] = valid

func set_plugin_enabled(plugin_id: String, value: bool) -> bool:
	if not _plugins.has(plugin_id):
		return false
	var plugin: SongPlugin = _plugins[plugin_id]
	plugin.enabled = value
	if not value:
		_health[plugin_id] = HealthState.UNAVAILABLE
	elif plugin.is_available():
		_health[plugin_id] = HealthState.HEALTHY
	plugin_state_changed.emit(plugin_id)
	return true

func is_plugin_available(plugin_id: String) -> bool:
	return _plugins.has(plugin_id) and (_plugins[plugin_id] as SongPlugin).is_available()

func get_plugin_health(plugin_id: String) -> int:
	if not _plugins.has(plugin_id) or not (_plugins[plugin_id] as SongPlugin).enabled:
		return HealthState.UNAVAILABLE
	return int(_health.get(plugin_id, HealthState.UNAVAILABLE))

func get_plugin_error(plugin_id: String) -> String:
	return str(_errors.get(plugin_id, ""))

func report_success(plugin_id: String) -> void:
	if not _plugins.has(plugin_id):
		return
	_failure_counts[plugin_id] = 0
	_errors[plugin_id] = ""
	_health[plugin_id] = HealthState.HEALTHY

func report_failure(plugin_id: String, error_code: String) -> void:
	if not _plugins.has(plugin_id):
		return
	var failures := int(_failure_counts.get(plugin_id, 0)) + 1
	_failure_counts[plugin_id] = failures
	_errors[plugin_id] = error_code
	_health[plugin_id] = HealthState.UNAVAILABLE if failures >= 3 or error_code == "offline" else HealthState.DEGRADED

func get_plugin(plugin_id: String) -> SongPlugin:
	return _plugins.get(plugin_id) as SongPlugin

func get_versions() -> Dictionary:
	var result: Dictionary = {}
	for plugin_id: Variant in _plugins:
		result[str(plugin_id)] = (_plugins[plugin_id] as SongPlugin).version
	return result

func _plugin_id(plugin: SongPlugin) -> String:
	if plugin.has_method("get_provider_id"):
		var provider_id := str(plugin.call("get_provider_id")).strip_edges()
		if not provider_id.is_empty() and provider_id != "base":
			return provider_id
	return plugin.id.strip_edges()
