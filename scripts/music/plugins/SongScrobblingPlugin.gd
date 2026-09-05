class_name SongScrobblingPlugin
extends SongPlugin

func _init() -> void:
	abilities = [SongPluginManager.PluginAbility.SCROBBLING]

func track_started(_track: OnlineTrack) -> void:
	pass

func track_completed(_track: OnlineTrack) -> void:
	pass
