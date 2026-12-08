extends Reference
# Destination definitions. Each moon is a parameter set for the facility
# generator plus a surface mood; no two landings generate the same layout.
class_name MoonDefs

const MOONS := [
	{
		"id": "kestrel", "name": "KESTREL-9", "risk": "LOW", "cost": 0,
		"width": 28, "height": 26, "rooms": 8, "basement": 0, "monsters": 1,
		"loot_density": 0.9, "richness": 1.0, "fog": Color(0.05, 0.06, 0.07),
		"sky": Color(0.03, 0.04, 0.06), "ground": Color(0.14, 0.14, 0.13),
		"facility": "KESTREL-9 RELAY STATION",
		"roster": ["stalker"],
	},
	{
		"id": "vantor", "name": "VANTOR-3", "risk": "MEDIUM", "cost": 12,
		"width": 32, "height": 30, "rooms": 10, "basement": 1, "monsters": 2,
		"loot_density": 1.1, "richness": 1.35, "fog": Color(0.07, 0.05, 0.05),
		"sky": Color(0.05, 0.03, 0.03), "ground": Color(0.17, 0.13, 0.11),
		"facility": "VANTOR-3 PROCESSING PLANT",
		"roster": ["stalker", "crawler", "mimic"],
	},
	{
		"id": "ashgrave", "name": "ASHGRAVE", "risk": "HIGH", "cost": 28,
		"width": 36, "height": 34, "rooms": 12, "basement": 1, "monsters": 3,
		"loot_density": 1.25, "richness": 1.7, "fog": Color(0.05, 0.07, 0.06),
		"sky": Color(0.02, 0.04, 0.03), "ground": Color(0.10, 0.13, 0.11),
		"facility": "ASHGRAVE DEEP LABORATORY",
		"roster": ["crawler", "stalker", "watcher", "lurker", "mimic", "brute"],
	},
]

static func get_moon(index: int) -> Dictionary:
	return MOONS[clamp(index, 0, MOONS.size() - 1)]

static func monster_roster(index: int) -> Array:
	var m = get_moon(index)
	return m.get("roster", ["stalker"])

static func count() -> int:
	return MOONS.size()

static func generator_params(index: int) -> Dictionary:
	var m = get_moon(index)
	return {
		"width": int(m["width"]),
		"height": int(m["height"]),
		"rooms": int(m["rooms"]),
		"underground": int(m["basement"]),
		"basement_rooms": 5,
		"monsters": int(m["monsters"]),
		"loot_density": float(m["loot_density"]),
		"facility_name": String(m["facility"]),
	}
