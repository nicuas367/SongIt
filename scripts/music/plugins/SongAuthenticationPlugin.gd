class_name SongAuthenticationPlugin
extends SongPlugin

func _init() -> void:
	abilities = [SongPluginManager.PluginAbility.AUTHENTICATION]

func login() -> bool:
	return false

func logout() -> void:
	pass

func is_authenticated() -> bool:
	return false

func get_user_profile() -> Dictionary:
	return {}
