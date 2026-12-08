extends Spatial
# The two ways out of a facility: the main airlock back to the landing site and
# the emergency fire exit on the far side.

var label = "exit"
var via_fire = false
var builder = null

func get_prompt() -> String:
	return "Leave via %s" % label

func interact(_player) -> void:
	if builder != null:
		builder.emit_signal("exit_used", via_fire)
