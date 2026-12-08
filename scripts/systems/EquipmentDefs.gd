extends Reference
# Everything the ship computer sells. Each entry has a real effect wired up in
# TerminalUI.buy(); nothing here is decoration.
class_name EquipmentDefs

const ITEMS := [
	{
		"id": "battery",
		"name": "Spare Battery",
		"price": 22,
		"desc": "Starts every landing with a full flashlight charge. Used up on landing.",
	},
	{
		"id": "lens",
		"name": "Focus Lens",
		"price": 45,
		"desc": "Permanent +30% flashlight range. One per crew.",
		"once": true,
	},
	{
		"id": "walkie",
		"name": "Walkie-Talkie",
		"price": 60,
		"desc": "Crew voices reach you at full volume anywhere in the facility.",
		"once": true,
	},
	{
		"id": "armor",
		"name": "Protective Gear",
		"price": 90,
		"desc": "Cuts monster damage by 35%. Heavy: you move 8% slower.",
		"once": true,
	},
	{
		"id": "shovel",
		"name": "Shovel",
		"price": 35,
		"desc": "Left click swings it: stuns a monster in front for 2.5 s. Costs stamina and makes noise.",
	},
	{
		"id": "stun",
		"name": "Stun Device",
		"price": 80,
		"desc": "Left click: stuns every monster within 6 m for 4 s. Two charges, refilled at the ship.",
	},
	{
		"id": "lockpick",
		"name": "Lockpicker",
		"price": 55,
		"desc": "Hold E on a locked door for 2.5 s to pick it open.",
		"once": true,
	},
	{
		"id": "radar",
		"name": "Radar",
		"price": 70,
		"desc": "Live readout of the nearest monster within 30 m and which way it is.",
		"once": true,
	},
	{
		"id": "medkit",
		"name": "Med Kit",
		"price": 30,
		"desc": "Patches you back to full health immediately.",
	},
]

static func get_item(id: String) -> Dictionary:
	for item in ITEMS:
		if String(item["id"]) == id:
			return item
	return {}
