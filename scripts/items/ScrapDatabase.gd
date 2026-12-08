extends Reference
# Every scrap type in VOIDSHIFT: original names, values, weights and the shape
# used to build its physics body. Value ranges are what the company pays.
class_name ScrapDatabase

const TYPES := [
	{"id": "pipe", "name": "Bent Pipe", "min": 9, "max": 18, "weight": 7.0, "mat": "scrap_e", "shape": "cylinder", "size": Vector3(0.22, 1.5, 0.22), "two_handed": false},
	{"id": "board", "name": "Circuit Board", "min": 24, "max": 46, "weight": 1.2, "mat": "scrap_d", "shape": "box", "size": Vector3(0.6, 0.08, 0.45), "two_handed": false},
	{"id": "canister", "name": "Coolant Canister", "min": 16, "max": 32, "weight": 11.0, "mat": "scrap_b", "shape": "cylinder", "size": Vector3(0.4, 1.0, 0.4), "two_handed": false},
	{"id": "servo", "name": "Servo Motor", "min": 22, "max": 41, "weight": 14.0, "mat": "scrap_e", "shape": "box", "size": Vector3(0.55, 0.5, 0.55), "two_handed": false},
	{"id": "slate", "name": "Data Slate", "min": 38, "max": 74, "weight": 2.0, "mat": "scrap_b", "shape": "box", "size": Vector3(0.5, 0.12, 0.35), "two_handed": false},
	{"id": "rod", "name": "Reactor Rod", "min": 78, "max": 132, "weight": 21.0, "mat": "scrap_c", "shape": "cylinder", "size": Vector3(0.3, 1.4, 0.3), "two_handed": true},
	{"id": "geiger", "name": "Geiger Unit", "min": 30, "max": 56, "weight": 4.5, "mat": "scrap_a", "shape": "box", "size": Vector3(0.45, 0.3, 0.3), "two_handed": false},
	{"id": "pump", "name": "Hydraulic Pump", "min": 48, "max": 88, "weight": 27.0, "mat": "scrap_e", "shape": "box", "size": Vector3(0.8, 0.6, 0.6), "two_handed": true},
	{"id": "lens", "name": "Ground Lens", "min": 18, "max": 38, "weight": 3.0, "mat": "scrap_d", "shape": "cylinder", "size": Vector3(0.5, 0.2, 0.5), "two_handed": false},
	{"id": "shard", "name": "Anomaly Shard", "min": 60, "max": 118, "weight": 5.5, "mat": "scrap_c", "shape": "box", "size": Vector3(0.35, 0.6, 0.35), "two_handed": false},
	{"id": "bolts", "name": "Crate of Bolts", "min": 12, "max": 24, "weight": 8.0, "mat": "scrap_a", "shape": "box", "size": Vector3(0.5, 0.4, 0.5), "two_handed": false},
	{"id": "rig", "name": "Welding Rig", "min": 34, "max": 66, "weight": 17.0, "mat": "scrap_a", "shape": "box", "size": Vector3(0.7, 0.45, 0.4), "two_handed": true},
]

static func random_type(rng: RandomNumberGenerator, richness: float = 1.0) -> Dictionary:
	# Richer moons weight the roll toward the expensive end of the table.
	var pick = TYPES[rng.randi_range(0, TYPES.size() - 1)]
	if richness > 1.0 and rng.randf() < clamp((richness - 1.0) * 0.5, 0.0, 0.7):
		pick = TYPES[rng.randi_range(TYPES.size() - 5, TYPES.size() - 1)]
	return pick

static func value_of(entry: Dictionary, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(int(entry["min"]), int(entry["max"]))

static func by_id(id: String) -> Dictionary:
	for t in TYPES:
		if String(t["id"]) == id:
			return t
	return TYPES[0]
