extends Spatial
# Scrap bay. Deposit whatever you are carrying; the terminal sells it later.

var world_ref = null

func get_prompt() -> String:
	return "Deposit scrap"

func interact(player) -> void:
	if world_ref == null:
		return
	if player.held_item == null:
		AudioDirector.play_at("error_beep", global_transform.origin, -8.0)
		world_ref.notify("Nothing to deposit - you are not carrying scrap")
		return
	world_ref.deposit_held()
