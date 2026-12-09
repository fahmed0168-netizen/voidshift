extends CanvasLayer

const UIKit = preload("res://scripts/ui/UIKit.gd")
const CanvasPanel = preload("res://scripts/ui/CanvasPanel.gd")
const EquipmentDefs = preload("res://scripts/systems/EquipmentDefs.gd")
const MoonDefs = preload("res://scripts/world/MoonDefs.gd")
# The ship computer screen: missions, scrap selling and gear.

var is_open = false
var world = null
var root: Control
var content: VBoxContainer
var outer: VBoxContainer
var tab = "mission"
var header: Label
var tabs = {}

func build(world_ref) -> void:
	world = world_ref
	layer = 10
	root = Control.new()
	root.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.025, 0.93)
	bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root.add_child(bg)
	# Same shape as the pause menu: the panel is capped to the canvas, and one
	# scroll container holds the whole screen so nothing is ever clipped away.
	var panel = CanvasPanel.new()
	panel.add_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.05, 0.06, 0.98), UIKit.ACCENT_DIM, 1))
	panel.setup(Vector2(900, 620))
	root.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	panel.add_child(scroll)
	outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_constant_override("separation", 10)
	scroll.add_child(outer)
	var title = UIKit.label("VOIDSHIFT SHIP COMPUTER", 26, UIKit.ACCENT, true, true)
	outer.add_child(title)
	header = UIKit.label("", 17, UIKit.TEXT_DIM, true)
	outer.add_child(header)
	var tab_row = HBoxContainer.new()
	tab_row.add_constant_override("separation", 8)
	outer.add_child(tab_row)
	for key in ["mission", "scrap", "gear"]:
		var b = UIKit.button(key.to_upper(), 18)
		b.connect("pressed", self, "_set_tab", [key])
		tab_row.add_child(b)
		tabs[key] = b
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_constant_override("separation", 6)
	outer.add_child(content)
	var footer = HBoxContainer.new()
	footer.add_constant_override("separation", 10)
	outer.add_child(footer)
	var close = UIKit.button("CLOSE  [ESC]", 18)
	close.connect("pressed", self, "_on_close")
	footer.add_child(close)

func open() -> void:
	# Panels are sized for the canvas, which the render scale shrinks.
	if is_inside_tree():
		get_tree().call_group("canvas_panels", "refit")
	if root == null:
		return
	is_open = true
	root.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh()

func close() -> void:
	is_open = false
	if root != null:
		root.visible = false

func _input(event):
	if not is_open:
		return
	if event.is_action_pressed("pause"):
		world.close_terminal()
		get_tree().set_input_as_handled()

func _set_tab(key: String) -> void:
	tab = key
	AudioDirector.play("ui_click", -6.0, 1.0)
	_refresh()

func _on_close() -> void:
	world.close_terminal()

func _refresh() -> void:
	if content == null:
		return
	for child in content.get_children():
		child.queue_free()
	header.text = "CYCLE %d   QUOTA %d/%d   CREDITS %d   DAYS LEFT %d" % [GameState.cycle, GameState.sold_this_cycle, GameState.quota, GameState.credits, GameState.days_left]
	match tab:
		"mission":
			_build_mission()
		"scrap":
			_build_scrap()
		"gear":
			_build_gear()

func _build_mission() -> void:
	content.add_child(UIKit.label("DESTINATIONS", 20, UIKit.TEXT, false, true))
	for i in range(MoonDefs.count()):
		var moon: Dictionary = MoonDefs.get_moon(i)
		var row = HBoxContainer.new()
		row.add_constant_override("separation", 12)
		var name_label = UIKit.label("%-12s  RISK %-6s  FUEL %d cr" % [String(moon["name"]), String(moon["risk"]), int(moon["cost"])], 18, UIKit.TEXT, true)
		name_label.rect_min_size = Vector2(420, 26)
		row.add_child(name_label)
		var can = GameState.credits >= int(moon["cost"]) and world.phase != "facility"
		var launch = UIKit.button("LAUNCH", 17)
		launch.disabled = not can
		launch.connect("pressed", self, "_on_launch", [i])
		row.add_child(launch)
		content.add_child(row)
	content.add_child(UIKit.spacer(10))
	var info = UIKit.label("Facility layouts are generated per landing. Scrap is only worth credits once it is in the ship and sold.", 16, UIKit.TEXT_DIM)
	info.autowrap = true
	info.rect_min_size = Vector2(1, 40)
	content.add_child(info)
	content.add_child(UIKit.spacer(14))
	content.add_child(UIKit.label("SHIFT", 20, UIKit.TEXT, false, true))
	var end_btn = UIKit.button("END DAY - RETURN TO ORBIT", 18, UIKit.WARN)
	end_btn.connect("pressed", self, "_on_end_day")
	# Keep the button its own width instead of stretching across the panel.
	var end_row = HBoxContainer.new()
	end_row.add_child(end_btn)
	var filler = Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_row.add_child(filler)
	content.add_child(end_row)
	# Own line, wrapping: beside the button this note made the row wider than the
	# panel at 50%, which is what drew a horizontal bar under DESTINATIONS.
	var note = UIKit.label("Leaving burns one day of the quota deadline.", 16, UIKit.TEXT_DIM, true)
	note.autowrap = true
	note.rect_min_size = Vector2(1, 22)
	content.add_child(note)

func _build_scrap() -> void:
	var total = GameState.ship_value()
	content.add_child(UIKit.label("SHIP HOLD   %d items   %d cr   %.1f kg" % [GameState.ship_scrap.size(), total, GameState.ship_weight()], 20, UIKit.TEXT, true))
	content.add_child(UIKit.spacer(6))
	if GameState.ship_scrap.size() == 0:
		content.add_child(UIKit.label("Hold is empty. Bring scrap back from the facility and deposit it at the bay.", 17, UIKit.TEXT_DIM))
	for entry in GameState.ship_scrap:
		var row = UIKit.label("  %-18s %4d cr   %5.1f kg" % [String(entry["name"]), int(entry["value"]), float(entry["weight"])], 17, UIKit.TEXT, true)
		content.add_child(row)
	content.add_child(UIKit.spacer(10))
	var sell = UIKit.button("SELL ALL  (%d cr)" % total, 18, UIKit.ACCENT)
	sell.disabled = total <= 0
	sell.connect("pressed", self, "_on_sell")
	content.add_child(sell)

func _build_gear() -> void:
	content.add_child(UIKit.label("EQUIPMENT", 20, UIKit.TEXT, false, true))
	for item in EquipmentDefs.ITEMS:
		var row = HBoxContainer.new()
		row.add_constant_override("separation", 12)
		var text = UIKit.label("%-14s %3d cr  %s" % [String(item["name"]), int(item["price"]), String(item["desc"])], 17, UIKit.TEXT, true)
		text.rect_min_size = Vector2(0, 24)
		row.add_child(text)
		var buy = UIKit.button("BUY", 17)
		var owned_once = bool(item.get("once", false)) and GameState.equipment_count(String(item["id"])) > 0
		buy.disabled = GameState.credits < int(item["price"]) or owned_once
		buy.connect("pressed", self, "_on_buy", [String(item["id"])])
		row.add_child(buy)
		content.add_child(row)
	content.add_child(UIKit.spacer(10))
	content.add_child(UIKit.label("Owned: spare batteries %d, focus lens %d" % [GameState.equipment_count("battery"), GameState.equipment_count("lens")], 16, UIKit.TEXT_DIM, true))

func _on_launch(index: int) -> void:
	AudioDirector.play("ui_confirm", -4.0)
	world.launch(index)

func _on_sell() -> void:
	world.sell_scrap()
	_refresh()

func _on_end_day() -> void:
	world.end_day()

func _on_buy(id: String) -> void:
	var item: Dictionary = EquipmentDefs.get_item(id)
	if item.empty():
		return
	if not GameState.spend(int(item["price"])):
		AudioDirector.play("error_beep", -6.0)
		return
	AudioDirector.play("ui_confirm", -4.0)
	match id:
		"medkit":
			if world.player != null:
				world.player.heal(Consts.MAX_HEALTH)
			world.notify("Med kit used - health restored")
		"lens":
			GameState.add_equipment("lens", 1)
			if world.player != null and world.player.flashlight != null:
				world.player.flashlight.spot_range = Consts.FLASHLIGHT_RANGE * 1.3
			world.notify("Focus lens fitted")
		_:
			GameState.add_equipment(id, 1)
			world.notify("Purchased %s" % String(item["name"]))
	_refresh()
