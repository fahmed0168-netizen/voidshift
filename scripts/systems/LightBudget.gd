extends Node
# A cap on how many facility lamps are lit at once.
#
# GLES2 adds every light it is handed to every surface it touches, so the facility's
# lamp count is a per-pixel cost on a fill-rate-bound card. Only the lamps near the
# player matter: the rest are behind walls or too far to read. Each tick this keeps
# the nearest N lit and the others off, which is the whole budget.
#
# A lamp does not switch off when it leaves the set. It fades out over FADE seconds
# and only then stops being drawn, because a lamp snapping off while its pool is on
# screen reads as a bug. The nearest set is re-sorted five times a second; the fade
# runs every frame so it is smooth at any frame rate.
#
# cap 0 means no budget at all (every lamp as built), and VS_LIGHTS overrides the
# cap so the cost of each N can be measured on the same seed and pose.
var fade := 0.35

var cap := 8
var lamps := []
var player = null
var _t := 0.0
var _warned := false
var _target := {}

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	var env = OS.get_environment("VS_LIGHTS")
	if env != "":
		cap = int(env)
	var fe = OS.get_environment("VS_FADE")
	if fe != "":
		fade = float(fe)
	set_process(true)

func setup(player_node, lamp_list: Array, cap_override: int = -1) -> void:
	player = player_node
	lamps = []
	_target = {}
	for l in lamp_list:
		if is_instance_valid(l):
			lamps.append(l)
			_target[l.get_instance_id()] = 1.0
	if cap_override >= 0:
		cap = cap_override
	if not _warned:
		_warned = true
		print("LIGHTBUDGET lamps=%d cap=%d" % [lamps.size(), cap])

func _process(delta):
	if lamps.size() == 0 or player == null or not is_instance_valid(player):
		return
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		_resort()
	_apply(delta)

func _resort() -> void:
	var unlimited = cap <= 0 or cap >= lamps.size()
	if unlimited:
		for l in lamps:
			if is_instance_valid(l):
				_target[l.get_instance_id()] = 1.0
		return
	var origin = player.global_transform.origin
	var scored = []
	for l in lamps:
		if is_instance_valid(l):
			scored.append([origin.distance_squared_to(l.global_transform.origin), l])
	scored.sort_custom(self, "_nearer")
	for i in range(scored.size()):
		_target[scored[i][1].get_instance_id()] = 1.0 if i < cap else 0.0

func _apply(delta) -> void:
	var step = delta / max(0.0001, fade)
	for l in lamps:
		if not is_instance_valid(l):
			continue
		var want = float(_target.get(l.get_instance_id(), 1.0))
		var now = float(l.budget_scale) if "budget_scale" in l else want
		if now < want:
			now = min(want, now + step)
		elif now > want:
			now = max(want, now - step)
		if "budget_scale" in l:
			l.budget_scale = now
		var lit = now > 0.02
		if l.visible != lit:
			l.visible = lit

func _nearer(a, b) -> bool:
	return a[0] < b[0]
