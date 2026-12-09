extends Node
# Run state for VOIDSHIFT: economy, quota, ship inventory, crew status.
# One authority for the numbers so single-player and the network host read
# the same source.

signal credits_changed
signal quota_changed
signal phase_changed
signal scrap_changed
signal equipment_changed
signal days_changed

enum Phase { MENU, SHIP, LANDED, DEAD, TERMINATED, CYCLE_COMPLETE }

var phase = Phase.MENU
var credits = Consts.STARTING_CREDITS
var quota = Consts.STARTING_QUOTA
var sold_this_cycle = 0
var days_left = Consts.DAYS_PER_CYCLE
var cycle = 1
var ship_scrap = []            # Array of Dictionary {id, name, value, weight}
var equipment = {"flashlight": 1, "shovel": 0, "battery": 1}
var current_moon = 0
var landings = 0
var total_earned = 0
var total_scrap = 0
var deaths = 0
var seed_base = 0

func _ready():
	randomize()
	seed_base = int(randi() % 1000000)

func start_new_run(forced_seed: int = -1) -> void:
	credits = Consts.STARTING_CREDITS
	quota = Consts.STARTING_QUOTA
	sold_this_cycle = 0
	days_left = Consts.DAYS_PER_CYCLE
	cycle = 1
	ship_scrap = []
	equipment = {"flashlight": 1, "shovel": 0, "battery": 1}
	current_moon = 0
	landings = 0
	total_earned = 0
	total_scrap = 0
	deaths = 0
	seed_base = forced_seed if forced_seed > 0 else int(randi() % 1000000)
	emit_signal("credits_changed")
	emit_signal("quota_changed")
	emit_signal("scrap_changed")
	emit_signal("equipment_changed")
	set_phase(Phase.SHIP)

func set_phase(p: int) -> void:
	phase = p
	emit_signal("phase_changed")

func ship_value() -> int:
	var total = 0
	for s in ship_scrap:
		total += int(s.get("value", 0))
	return total

func ship_weight() -> float:
	var w = 0.0
	for s in ship_scrap:
		w += float(s.get("weight", 0.0))
	return w

func deposit_scrap(data: Dictionary) -> void:
	# In co-op the host owns the ship hold. A client asks the host instead of
	# writing its own copy, so every crew member sees the same hold.
	if Net.active() and not Net.is_host:
		Net.rpc_id(1, "net_deposit", data)
		return
	ship_scrap.append(data)
	total_scrap += 1
	emit_signal("scrap_changed")
	if Net.active() and Net.is_host:
		Net.broadcast_ship_scrap(ship_scrap)

func apply_ship_scrap(list: Array) -> void:
	ship_scrap = []
	for e in list:
		ship_scrap.append(e)
	emit_signal("scrap_changed")

func apply_econ(c: int, q: int, sold: int, days: int, cyc: int) -> void:
	credits = c
	quota = q
	sold_this_cycle = sold
	days_left = days
	cycle = cyc
	emit_signal("credits_changed")
	emit_signal("quota_changed")

func sell_all() -> int:
	if Net.active() and not Net.is_host:
		Net.rpc_id(1, "net_sell_request")
		return 0
	var value = ship_value()
	if value <= 0:
		return 0
	credits += value
	sold_this_cycle += value
	total_earned += value
	ship_scrap = []
	emit_signal("credits_changed")
	emit_signal("quota_changed")
	emit_signal("scrap_changed")
	if Net.active() and Net.is_host:
		Net.broadcast_ship_scrap(ship_scrap)
		Net.broadcast_econ()
	return value

func quota_progress() -> float:
	if quota <= 0:
		return 1.0
	return clamp(float(sold_this_cycle) / float(quota), 0.0, 1.0)

func quota_met() -> bool:
	return sold_this_cycle >= quota

func can_afford(price: int) -> bool:
	return credits >= price

func spend(amount: int) -> bool:
	if credits < amount:
		return false
	credits -= amount
	emit_signal("credits_changed")
	return true

func add_equipment(id: String, n: int = 1) -> void:
	equipment[id] = int(equipment.get(id, 0)) + n
	emit_signal("equipment_changed")

func use_equipment(id: String) -> bool:
	var n = int(equipment.get(id, 0))
	if n <= 0:
		return false
	equipment[id] = n - 1
	emit_signal("equipment_changed")
	return true

func equipment_count(id: String) -> int:
	return int(equipment.get(id, 0))

# Called when the crew leaves a moon. Returns a report dictionary.
func end_landing() -> Dictionary:
	landings += 1
	days_left -= 1
	var report = {"quota_met": quota_met(), "terminated": false, "cycle_complete": false, "cycle_done": cycle}
	if days_left <= 0:
		if quota_met():
			report["cycle_complete"] = true
			_advance_cycle()
		else:
			report["terminated"] = true
			set_phase(Phase.TERMINATED)
	else:
		set_phase(Phase.SHIP)
	emit_signal("quota_changed")
	emit_signal("days_changed")
	return report

func _advance_cycle() -> void:
	credits += Consts.QUOTA_GRACE_CREDITS
	cycle += 1
	quota = int(round(float(quota) * Consts.QUOTA_GROWTH))
	sold_this_cycle = 0
	days_left = Consts.DAYS_PER_CYCLE
	emit_signal("credits_changed")

func summary() -> String:
	return "cycle %d  quota %d  sold %d  credits %d  days %d" % [cycle, quota, sold_this_cycle, credits, days_left]
