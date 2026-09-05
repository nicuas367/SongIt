class_name SongPlugin
extends RefCounted

var id: String = ""
var name: String = ""
var version: String = "1.0.0"
var abilities: Array[int] = []
var enabled: bool = true
var initialized: bool = false

func initialize(_context: Variant = null) -> bool:
	initialized = true
	return true

func shutdown() -> void:
	initialized = false

func is_available() -> bool:
	return enabled and initialized

func supports(ability: int) -> bool:
	return abilities.has(ability)
