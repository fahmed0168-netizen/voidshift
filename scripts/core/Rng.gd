extends Reference
# Deterministic RNG wrapper so facility layouts, loot and monsters can be
# reproduced from a seed in tests and bug reports.
class_name Rng

var _rng = RandomNumberGenerator.new()

func _init(seed_value: int = 0):
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value

func seed_of() -> int:
	return _rng.seed

func i(min_v: int, max_v: int) -> int:
	return _rng.randi_range(min_v, max_v)

func f(min_v: float, max_v: float) -> float:
	return _rng.randf_range(min_v, max_v)

func chance(p: float) -> bool:
	return _rng.randf() < p

func pick(arr: Array):
	return arr[_rng.randi_range(0, arr.size() - 1)]

func shuffle(arr: Array) -> Array:
	# Fisher-Yates against our own stream, so layout order is seed-stable.
	for i in range(arr.size() - 1, 0, -1):
		var j = _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
	return arr
