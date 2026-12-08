extends Spatial
# A hatch on the surface: the facility airlock or the emergency fire exit.

var label = "airlock"
var via_fire = false
var world_ref = null

func get_prompt() -> String:
	return "Enter facility via %s" % label

func interact(_player) -> void:
	if world_ref != null:
		world_ref.enter_facility(via_fire)
