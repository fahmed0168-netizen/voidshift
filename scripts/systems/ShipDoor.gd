extends Spatial
# Ship airlock: sealed in orbit, opens onto the landing site when landed.

var world_ref = null

func get_prompt() -> String:
	if world_ref == null:
		return "Ship door"
	if world_ref.phase == "orbit":
		return "Ship door (sealed in orbit)"
	return "Leave ship" if world_ref.player_inside else "Enter ship"

func interact(_player) -> void:
	if world_ref == null:
		return
	if world_ref.phase == "orbit":
		AudioDirector.play_at("error_beep", global_transform.origin, -6.0)
		world_ref.notify("Door sealed until we are on a moon")
		return
	world_ref.toggle_ship_door()
