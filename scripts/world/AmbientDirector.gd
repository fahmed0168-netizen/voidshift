extends Node
# Facility ambience. Random creaks, drips, machines and distant growls placed
# around the player so the dark is never silent. The loud events are also noises
# the monsters hear, which is how a clank in the next room pulls something off
# your trail - or brings it toward you.

const EVENTS = [
	{"key": "creak_1", "db": -15.0, "noise": 0.0},
	{"key": "creak_2", "db": -15.0, "noise": 0.0},
	{"key": "drip_1", "db": -17.0, "noise": 0.0},
	{"key": "drip_2", "db": -17.0, "noise": 0.0},
	{"key": "machine_1", "db": -18.0, "noise": 5.0},
	{"key": "clank_1", "db": -13.0, "noise": 13.0},
	{"key": "clank_2", "db": -13.0, "noise": 13.0},
	{"key": "monster_growl_2", "db": -21.0, "noise": 0.0},
	{"key": "door_close", "db": -19.0, "noise": 11.0},
]

var world = null
var nav = null
var offset = Vector3.ZERO
var active = false
var timer = 8.0
var fired = 0

func _process(delta):
	if not active or world == null or world.player == null:
		return
	timer -= delta
	if timer > 0.0:
		return
	timer = rand_range(7.0, 19.0)
	fire()

func fire() -> void:
	var ev = EVENTS[randi() % EVENTS.size()]
	var origin: Vector3 = world.player.global_transform.origin
	var angle = randf() * TAU
	var dist = rand_range(5.0, 16.0)
	var pos = origin + Vector3(cos(angle) * dist, rand_range(-0.5, 1.5), sin(angle) * dist)
	AudioDirector.play_at(String(ev["key"]), pos, float(ev["db"]), rand_range(0.9, 1.08), 9.0)
	fired += 1
	var loud = float(ev["noise"])
	if loud > 0.0:
		world._on_noise(pos, loud)
