extends Node
# Sends your position to the crew, applies theirs, and puts a dead crew member's
# camera on someone still breathing.

var world = null
var _acc := 0.0

func _process(delta):
	if world == null or not Net.active():
		return
	var p = world.player
	if p == null:
		return
	_acc += delta
	if _acc >= 0.05:
		_acc = 0.0
		if not p.dead:
			Net.broadcast_state(p.global_transform.origin, p.rotation.y, p.crouching, _held_name(p))
	if p.dead:
		_follow_crewmate(delta)

func _held_name(p) -> String:
	var it = p.held_item
	if it == null or not is_instance_valid(it):
		return ""
	var dn = it.get("display_name")
	if dn != null:
		return String(dn)
	return "held"

func _follow_crewmate(_delta) -> void:
	var best = null
	for id in world.net_players.keys():
		var rp = world.net_players[id]
		if is_instance_valid(rp):
			best = rp
			break
	if best == null:
		return
	var eye: Vector3 = best.global_transform.origin + Vector3(0, 2.4, 3.2)
	world.player.global_transform.origin = world.player.global_transform.origin.linear_interpolate(eye, 0.08)
