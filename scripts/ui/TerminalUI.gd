extends CanvasLayer
const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
const DesignCanvas = preload("res://scripts/ui/DesignCanvas.gd")
const EquipmentDefs = preload("res://scripts/systems/EquipmentDefs.gd")
const MoonDefs = preload("res://scripts/world/MoonDefs.gd")
# The ship computer screen: missions, scrap selling and gear. Every tab is laid
# out at fixed design coordinates inside one panel, so the rows are on screen at
# every render scale instead of behind a scrollbar.

var is_open = false
var world = null
var root: Control
var content: Control
var tab = "mission"
var header: Label
var tabs = {}

func build(world_ref) -> void:
	world = world_ref
	layer = 10
	root = Control.new()
	root.set_script(DesignCanvas)
	root.visible = false
	add_child(root)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.025, 0.93)
	Layout.at(bg, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root.add_child(bg)
	var panel = UIKit.panel(Color(0.03, 0.05, 0.06, 0.98), UIKit.ACCENT_DIM)
	Layout.at(panel, 150, 20, 980, 680)
	root.add_child(panel)
	var title = UIKit.label("VOIDSHIFT SHIP COMPUTER", 26, UIKit.ACCENT, true, true)
	Layout.at(title, 24, 20, 700, 34)
	panel.add_child(title)
	header = UIKit.label("", 17, UIKit.TEXT_DIM, true)
	Layout.at(header, 24, 58, 932, 24)
	panel.add_child(header)
	var x := 24.0
	for key in ["mission", "scrap", "gear"]:
		var b = UIKit.button(key.to_upper(), 18)
		b.connect("pressed", self, "_set_tab", [key])
		Layout.at(b, x, 90, 120, 40)
		panel.add_child(b)
		tabs[key] = b
		x += 130.0
	content = Control.new()
	Layout.at(content, 24, 146, 932, 452)
	panel.add_child(content)
	var close = UIKit.button("CLOSE  [ESC]", 18)
	close.connect("pressed", self, "_on_close")
	Layout.at(close, 24, 616, 180, 40)
	panel.add_child(close)

func open() -> void:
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
		content.remove_child(child)
		child.queue_free()
	header.text = "CYCLE %d   QUOTA %d/%d   CREDITS %d   DAYS LEFT %d" % [GameState.cycle, GameState.sold_this_cycle, GameState.quota, GameState.credits, GameState.days_left]
	match tab:
		"mission":
			_build_mission()
		"scrap":
			_build_scrap()
		"gear":
			_build_gear()

# A label on the left, a button on the right of the same design row. Returns the
# y of the next row.
func _row(y: float, left: Control, lw: float, right: Control, rx: float, rw: float, h: float) -> float:
	Layout.at(left, 0, y, lw, h)
	content.add_child(left)
	if right != null:
		Layout.at(right, rx, y, rw, h)
		content.add_child(right)
	return y + h + 8.0

func _build_mission() -> void:
	var y := 0.0
	var head = UIKit.label("DESTINATIONS", 20, UIKit.TEXT, false, true)
	Layout.at(head, 0, y, 600, 28)
	content.add_child(head)
	y += 36.0
	for i in range(MoonDefs.count()):
		var moon: Dictionary = MoonDefs.get_moon(i)
		var name_label = UIKit.label("%-12s  RISK %-6s  FUEL %d cr" % [String(moon["name"]), String(moon["risk"]), int(moon["cost"])], 18, UIKit.TEXT, true)
		var can = GameState.credits >= int(moon["cost"]) and world.phase != "facility"
		var launch = UIKit.button("LAUNCH", 17)
		launch.disabled = not can
		launch.connect("pressed", self, "_on_launch", [i])
		y = _row(y, name_label, 470.0, launch, 490.0, 120.0, 34.0)
	var info = UIKit.label("Facility layouts are generated per landing. Scrap is only worth credits once it is in the ship and sold.", 16, UIKit.TEXT_DIM)
	content.add_child(info)
	Layout.autowrap(info, 0, y + 4.0, 760, 44)
	y += 58.0
	var shift = UIKit.label("SHIFT", 20, UIKit.TEXT, false, true)
	Layout.at(shift, 0, y, 600, 28)
	content.add_child(shift)
	y += 36.0
	var end_btn = UIKit.button("END DAY - RETURN TO ORBIT", 18, UIKit.WARN)
	end_btn.connect("pressed", self, "_on_end_day")
	Layout.at(end_btn, 0, y, 320, Layout.button_h(18))
	content.add_child(end_btn)
	y += Layout.button_h(18) + 10.0
	var note = UIKit.label("Leaving burns one day of the quota deadline.", 16, UIKit.TEXT_DIM, true)
	Layout.at(note, 0, y, 600, 22)
	content.add_child(note)

func _build_scrap() -> void:
	var y := 0.0
	var total = GameState.ship_value()
	var head = UIKit.label("SHIP HOLD   %d items   %d cr   %.1f kg" % [GameState.ship_scrap.size(), total, GameState.ship_weight()], 20, UIKit.TEXT, true)
	Layout.at(head, 0, y, 932, 28)
	content.add_child(head)
	y += 36.0
	if GameState.ship_scrap.size() == 0:
		var empty = UIKit.label("Hold is empty. Bring scrap back from the facility and deposit it at the bay.", 17, UIKit.TEXT_DIM)
		Layout.at(empty, 0, y, 760, 24)
		content.add_child(empty)
		y += 32.0
	var shown := 0
	for entry in GameState.ship_scrap:
		if shown >= 8:
			break
		var row = UIKit.label("  %-18s %4d cr   %5.1f kg" % [String(entry["name"]), int(entry["value"]), float(entry["weight"])], 17, UIKit.TEXT, true)
		Layout.at(row, 0, y, 600, 24)
		content.add_child(row)
		y += 28.0
		shown += 1
	if GameState.ship_scrap.size() > 8:
		var more = UIKit.label("and %d more in the hold" % (GameState.ship_scrap.size() - 8), 16, UIKit.TEXT_DIM, true)
		Layout.at(more, 0, y, 600, 22)
		content.add_child(more)
		y += 26.0
	y += 10.0
	var sell = UIKit.button("SELL ALL  (%d cr)" % total, 18, UIKit.ACCENT)
	sell.disabled = total <= 0
	sell.connect("pressed", self, "_on_sell")
	Layout.at(sell, 0, y, 300, Layout.button_h(18))
	content.add_child(sell)

func _build_gear() -> void:
	# Two columns of four: eight items with a sentence each do not fit one column
	# of a 640 tall panel without a scrollbar.
	var head = UIKit.label("EQUIPMENT", 20, UIKit.TEXT, false, true)
	Layout.at(head, 0, 0, 600, 28)
	content.add_child(head)
	var i := 0
	for item in EquipmentDefs.ITEMS:
		var cx := 0.0 if i % 2 == 0 else 480.0
		var cy := 40.0 + float(i / 2) * 76.0
		var text = UIKit.label("%s   %d cr" % [String(item["name"]), int(item["price"])], 17, UIKit.TEXT, true)
		Layout.at(text, cx, cy, 300, 24)
		content.add_child(text)
		var buy = UIKit.button("BUY", 17)
		var owned_once = bool(item.get("once", false)) and GameState.equipment_count(String(item["id"])) > 0
		buy.disabled = GameState.credits < int(item["price"]) or owned_once
		buy.connect("pressed", self, "_on_buy", [String(item["id"])])
		Layout.at(buy, cx + 320, cy - 2, 110, 32)
		content.add_child(buy)
		var desc = UIKit.label(_wrap_text(String(item["desc"]), 52), 15, UIKit.TEXT_DIM, true)
		Layout.at(desc, cx, cy + 28, 440, 40)
		content.add_child(desc)
		i += 1
	var rows := int(ceil(float(i) / 2.0))
	var owned = UIKit.label("Owned: spare batteries %d, focus lens %d" % [GameState.equipment_count("battery"), GameState.equipment_count("lens")], 16, UIKit.TEXT_DIM, true)
	Layout.at(owned, 0, 44.0 + float(rows) * 76.0, 700, 22)
	content.add_child(owned)

# Break a sentence into lines of at most n characters on a space, so a long
# description stays inside its cell instead of widening it.
func _wrap_text(text: String, n: int) -> String:
	var words = text.split(" ")
	var out = ""
	var line = ""
	for w in words:
		var cand = String(w) if line == "" else line + " " + String(w)
		if cand.length() > n and line != "":
			out += line + "\n"
			line = String(w)
		else:
			line = cand
	if line != "":
		out += line
	return out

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
