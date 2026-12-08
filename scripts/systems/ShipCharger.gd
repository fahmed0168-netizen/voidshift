extends Spatial
# Battery charging post for the flashlight.

var world_ref = null

func get_prompt() -> String:
	return "Charge flashlight battery"

func interact(player) -> void:
	AudioDirector.play_at("beep", global_transform.origin, -6.0, 1.2)
	player.recharge_battery(Consts.FLASHLIGHT_MAX_BATTERY)
	if world_ref != null:
		world_ref.notify("Flashlight battery charged")
