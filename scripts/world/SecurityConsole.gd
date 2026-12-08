extends Spatial
# Wall console that powers a vault door open. Real interaction, no key item.

var target_door: Spatial = null
var _used = false

func get_prompt() -> String:
	return "Console (open vault)" if not _used else "Console (vault open)"

func interact(_player) -> void:
	if _used:
		return
	_used = true
	AudioDirector.play_at("beep", global_transform.origin, -2.0, 1.1)
	if target_door != null:
		target_door.unlock()
		target_door.set_open(true)
