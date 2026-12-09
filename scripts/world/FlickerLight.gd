extends OmniLight
# Failing facility lighting: irregular flicker, occasional full dropouts.

var base_energy = 1.0
# Set by the light budget: 1 while the lamp is inside the budget, ramped to 0 when
# it leaves it, so a lamp dims out instead of snapping off mid-view.
var budget_scale = 1.0
var flicker = true
var _t = 0.0
var _next = 0.0
var _off_until = 0.0

func _ready():
	shadow_enabled = false
	_next = randf() * 3.0
	_t = randf() * 10.0

func _process(delta):
	if not flicker:
		light_energy = base_energy * budget_scale
		return
	_t += delta
	if _t >= _next:
		_next = _t + randf() * 4.0 + 0.6
		if randf() < 0.35:
			_off_until = _t + randf() * 0.45 + 0.05
	if _t < _off_until:
		light_energy = base_energy * 0.05 * budget_scale
	else:
		var wobble = 0.85 + 0.15 * sin(_t * 11.0) + randf() * 0.05
		light_energy = base_energy * wobble * budget_scale
