extends Node
# A cap on how many facility lamps are lit at once.
#
# GLES2 adds every light it is handed to every surface it touches, so the facility's
# lamp count is a per-pixel cost on a fill-rate-bound card. Only the lamps near the
# player matter: the rest are behind walls or too far to read. Each tick this keeps
# the nearest N lit and switches the others off, which is the whole budget. A cap of
# 0 means no budget at all (every lamp as built), and VS_LIGHTS overrides the cap so
# the cost of each N can be measured on the same seed and pose.
var cap := 8
var lamps := []
var player = null
var _t := 0.0
var _warned := false

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	var env = OS.get_environment("VS_LIGHTS")
	if env != "":
		cap = int(env)
	set_process(true)

func setup(player_node, lamp_list: Array, cap_override: int = -1) -> void:
	player = player_node
	lamps = []
	for l in lamp_list:
		if is_instance_valid(l):
			lamps.append(l)
	if cap_override >= 0:
		cap = cap_override
	if not _warned:
		_warned = true
		print("LIGHTBUDGET lamps=%d cap=%d" % [lamps.size(), cap])

func _process(delta):
	if lamps.size() == 0 or player == null or not is_instance_valid(player):
		return
	_t += delta
	if _t < 0.2:
		return
	_t = 0.0
	if cap <= 0 or cap >= lamps.size():
		for l in lamps:
			if is_instance_valid(l) and not l.visible:
				l.visible = true
		return
	var origin = player.global_transform.origin
	var scored = []
	for l in lamps:
		if is_instance_valid(l):
			scored.append([origin.distance_squared_to(l.global_transform.origin), l])
	scored.sort_custom(self, "_nearer")
	for i in range(scored.size()):
		var lamp = scored[i][1]
		var want = i < cap
		if lamp.visible != want:
			lamp.visible = want

func _nearer(a, b) -> bool:
	return a[0] < b[0]
