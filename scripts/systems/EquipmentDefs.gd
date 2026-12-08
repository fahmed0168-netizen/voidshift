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
