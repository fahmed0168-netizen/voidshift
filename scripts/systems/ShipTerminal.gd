extends Spatial
# The ship computer. Opens the terminal overlay: missions, selling, gear.

var world_ref = null

func get_prompt() -> String:
	return "Use ship computer"

func interact(_player) -> void:
	if world_ref != null:
		world_ref.open_terminal()
