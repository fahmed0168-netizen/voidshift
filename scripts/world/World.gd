extends Spatial

const MoonDefs = preload("res://scripts/world/MoonDefs.gd")
const SurfaceBuilder = preload("res://scripts/world/SurfaceBuilder.gd")
const ShipBuilder = preload("res://scripts/world/ShipBuilder.gd")
const FacilityBuilder = preload("res://scripts/world/FacilityBuilder.gd")
const FacilityEvents = preload("res://scripts/world/FacilityEvents.gd")
const Culler = preload("res://scripts/world/Culler.gd")
const LightBudget = preload("res://scripts/systems/LightBudget.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
const FacilityGenerator = preload("res://scripts/world/FacilityGenerator.gd")
const ScrapDatabase = preload("res://scripts/items/ScrapDatabase.gd")
# The playable scene: ship, moon surface, facility, crew, monsters and the
# transitions between them. Everything else is a helper this node drives.

const FACILITY_OFFSET := Vector3(1000, 0, 0)

var materials
var ship: ShipBuilder
var surface: SurfaceBuilder
var facility: FacilityBuilder
var facility_events = null
var culler = null
var light_budget = null
var player
var hud
var terminal_ui
var report_ui
var pause_menu
var monitor
var monsters = []
var net_players = {}
var _net_sync = null
var scrap_items = []
var phase = "orbit"
const MONSTER_SCRIPTS := {
	"stalker": "res://scripts/ai/Stalker.gd",
	"crawler": "res://scripts/ai/Crawler.gd",
	"watcher": "res://scripts/ai/Watcher.gd",
	"lurker": "res://scripts/ai/Lurker.gd",
	"mimic": "res://scripts/ai/Mimic.gd",
	"brute": "res://scripts/ai/Brute.gd",
}

var moon_index = 0
var last_gen_seed = 0
# Set before launch() to make a run reproducible: capture and perf harnesses pin
# this so two frames can be compared pixel for pixel.
var pinned_gen_seed = 0
var ambience = null
var player_inside = true
var facility_offset = FACILITY_OFFSET
var _env: Environment
var _sun: DirectionalLight
var _world_env: WorldEnvironment
var _spawn_rng = RandomNumberGenerator.new()
# 3D is drawn into its own viewport at Settings.render_scale() of the window and
# scaled up to fill it, so the pixel count drops while the HUD stays at full
# resolution. On a fill-rate-limited card this is the cheapest frame time there
# is: same shaders, fewer pixels.
var _view_check := 0.0
var _boot_logged := false

func _ready():
	randomize()
	materials = MaterialLibrary.new()
	WorldMaterials.set_library(materials)
	_setup_environment()
	ship = ShipBuilder.new()
	ship.build(self, materials, self)
	_spawn_player()
	_build_ui()
	monitor = load("res://scripts/systems/CrewMonitor.gd").new()
	monitor.build(self, ship)
	phase = "orbit"
	GameState.set_phase(GameState.Phase.SHIP)
	AudioDirector.set_ambient("amb_ship", 2.0, -12.0)
	var cs = get_tree().current_scene
	if cs != null and cs.name == "World":
		_log_boot()
	hud.set_location("SHIP - ORBIT")
	hud.set_moon("-")
	_setup_net()

func _setup_net() -> void:
	if _net_sync != null or not Net.active():
		return
	if Net.my_id == 0:
		Net.my_id = get_tree().get_network_unique_id()
	Net.connect("state_received", self, "_on_net_state")
	Net.connect("roster_changed", self, "_on_net_roster")
	Net.connect("scrap_taken", self, "net_remove_scrap")
	var voice = load("res://scripts/net/VoiceChat.gd").new()
	voice.name = "Voice"
	voice.world = self
	add_child(voice)
	_net_sync = load("res://scripts/net/NetSync.gd").new()
	_net_sync.name = "NetSync"
	_net_sync.world = self
	add_child(_net_sync)
	_on_net_roster()
	notify("CREW LINK UP - %d aboard" % Net.peer_count())

func _on_net_roster() -> void:
	for id in Net.names.keys():
		var pid = int(id)
		if pid == Net.my_id:
			continue
		if not net_players.has(pid):
			_spawn_remote(pid)

func _spawn_remote(pid: int) -> void:
	var rp = Spatial.new()
	rp.name = "Crew%d" % pid
	rp.set_script(load("res://scripts/net/RemotePlayer.gd"))
	rp.translation = ship.spawn_point + Vector3(0.9, 0, 0.6)
	add_child(rp)
	net_players[pid] = rp

func _on_net_state(pid, pos, yaw, crouch = false, held = "") -> void:
	var key = int(pid)
	if key == Net.my_id:
		return
	if net_players.has(key) and is_instance_valid(net_players[key]):
		net_players[key].set_target(pos, yaw, bool(crouch), String(held))
	elif Net.active():
		_spawn_remote(key)

func _set_ambient(energy: float) -> void:
	if _env != null:
		_env.ambient_light_energy = energy
		_env.ambient_light_sky_contribution = 0.0

func _write_perf_log(text: String) -> void:
	var f = File.new()
	if f.file_exists("user://perf_log.txt") and f.open("user://perf_log.txt", File.READ_WRITE) == OK:
		f.seek_end()
	else:
		if f.open("user://perf_log.txt", File.WRITE) != OK:
			return
	f.store_line(text)
	f.close()

func _log_boot() -> void:
	if _boot_logged:
		return
	_boot_logged = true
	var d = OS.get_datetime()
	var stamp = "%04d-%02d-%02d %02d:%02d:%02d" % [int(d["year"]), int(d["month"]), int(d["day"]), int(d["hour"]), int(d["minute"]), int(d["second"])]
	_write_perf_log("")
	_write_perf_log("== VOIDSHIFT boot %s ==" % stamp)
	_write_perf_log("adapter=%s | vendor=%s | os=%s" % [VisualServer.get_video_adapter_name(), VisualServer.get_video_adapter_vendor(), OS.get_name()])
	_write_perf_log("window=%s | screen=%s | viewport=%s | render_scale=%.2f" % [str(OS.window_size), str(OS.get_screen_size()), str(get_viewport().size), Settings.render_scale()])
	_write_perf_log("shadows=%d | fog=%d | vsync=%s | fullscreen=%s | driver=%d" % [Settings.shadows, Settings.fog_quality, str(Settings.vsync), str(Settings.fullscreen), OS.get_current_video_driver()])
	_write_perf_log("log=%s" % OS.get_user_data_dir())
	_sample_boot_frames()

func _sample_boot_frames() -> void:
	for i in range(45):
		yield(get_tree(), "idle_frame")
	var times = []
	var prev = OS.get_ticks_usec()
	for i in range(120):
		yield(get_tree(), "idle_frame")
		var now = OS.get_ticks_usec()
		times.append((now - prev) / 1000.0)
		prev = now
	times.sort()
	var p50: float = float(times[times.size() / 2])
	var p95: float = float(times[int(times.size() * 0.95)])
	_write_perf_log("ship frame_ms p50=%.2f p95=%.2f fps_p50=%.1f nodes=%d" % [p50, p95, 1000.0 / max(0.01, p50), get_tree().get_node_count()])

func _setup_environment() -> void:
	_env = Environment.new()
	# Flat background instead of a procedural sky. The sky shader is drawn over
	# every pixel the world does not cover, in all three scenes, and measured at
	# 15-20% of the frame on a fill-rate-limited card. Ambient does not read the
	# sky (sky contribution is 0), so only the background colour changes.
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.06, 0.07, 0.09)
	_env.ambient_light_color = Color(0.34, 0.37, 0.42)
	_env.ambient_light_sky_contribution = 0.0
	_env.ambient_light_energy = 0.20
	_env.fog_enabled = Settings.fog_enabled()
	_env.fog_color = Color(0.05, 0.06, 0.07)
	_env.fog_depth_begin = 5.0
	_env.fog_depth_end = Settings.fog_distance()
	_env.fog_depth_curve = 1.2
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 0.82
	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)
	_sun = DirectionalLight.new()
	_sun.rotation_degrees = Vector3(-52, 34, 0)
	_sun.light_energy = 0.35
	_sun.light_color = Color(0.55, 0.6, 0.75)
	_sun.shadow_enabled = Settings.shadow_enabled()
	_sun.directional_shadow_mode = DirectionalLight.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 40.0
	add_child(_sun)

# The sun's shadow map belongs outdoors. Every ceiling in the game is built with
# shadow casting off (MeshBuilder does that for the "ceiling" key), so inside the
# ship and the facility the roof does not block the sun and its shadow map paints
# the shadow of interior geometry straight onto the interior floor: that was the
# stepped dark line across the facility floor. Shadows are only on outdoors, where
# there is a roof of sky and nothing to leak through.
func _sync_sun_shadow() -> void:
	if _sun == null:
		return
	# Outdoors is the moon surface: landed, and the player out of the ship. Inside
	# the ship and inside the facility the roof cannot block the sun, so the sun
	# does not cast shadows there at all.
	var want: bool = Settings.shadow_enabled() and phase == "landed" and not player_inside
	if OS.get_environment("VS_OLDSHADOW") != "":
		want = Settings.shadow_enabled()
	if _sun.shadow_enabled != want:
		_sun.shadow_enabled = want

func _spawn_player() -> void:
	player = KinematicBody.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player/Player.gd"))
	player.translation = ship.spawn_point
	add_child(player)
	player.world = self
	player.connect("died", self, "_on_player_died")
	player.connect("noise_made", self, "_on_noise")

func _build_ui() -> void:
	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/ui/HUD.gd"))
	hud.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(hud)
	hud.bind(player, self)
	terminal_ui = CanvasLayer.new()
	terminal_ui.name = "TerminalUI"
	terminal_ui.set_script(load("res://scripts/ui/TerminalUI.gd"))
	terminal_ui.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(terminal_ui)
	terminal_ui.build(self)
	report_ui = CanvasLayer.new()
	report_ui.name = "ReportUI"
	report_ui.set_script(load("res://scripts/ui/ReportUI.gd"))
	report_ui.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(report_ui)
	report_ui.build(self)
	pause_menu = CanvasLayer.new()
	pause_menu.name = "PauseMenu"
	pause_menu.set_script(load("res://scripts/ui/PauseMenu.gd"))
	pause_menu.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(pause_menu)
	pause_menu.build(self)

# --- terminal actions ------------------------------------------------------

func open_terminal() -> void:
	if terminal_ui.is_open:
		return
	terminal_ui.open()
	set_hud_hidden(true)
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_terminal() -> void:
	if not terminal_ui.is_open:
		return
	terminal_ui.close()
	set_hud_hidden(false)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func launch(index: int) -> void:
	if phase != "orbit" and phase != "landed":
		return
	var moon: Dictionary = MoonDefs.get_moon(index)
	var cost = int(moon["cost"])
	if cost > 0 and not GameState.spend(cost):
		notify("Not enough credits for fuel (%d cr needed)" % cost)
		return
	close_terminal()
	moon_index = index
	GameState.current_moon = index
	_clear_world()
	_spawn_rng.seed = GameState.seed_base + GameState.landings * 7919 + index * 131
	print("LAUNCH seed_base=%d landings=%d index=%d rng_seed=%d" % [GameState.seed_base, GameState.landings, index, _spawn_rng.seed])
	surface = SurfaceBuilder.new()
	surface.build(self, materials, moon, self)
	var generator = FacilityGenerator.new()
	var gen_seed = pinned_gen_seed if pinned_gen_seed > 0 else _spawn_rng.randi()
	last_gen_seed = gen_seed
	var layout = generator.generate(gen_seed, MoonDefs.generator_params(index))
	print("LAUNCH gen_seed=%d loot_flat=%d rooms=%d" % [gen_seed, (layout.get("loot_flat", []) as Array).size(), (layout.get("levels", [{}])[0].get("rooms", []) as Array).size()])
	if layout.empty():
		notify("Facility survey failed - try another moon")
		_clear_world()
		return
	facility = FacilityBuilder.new()
	# Decoration must come from the run seed too, or two machines build
	# different facilities from the same layout.
	facility.rng.seed = GameState.seed_base + index * 977 + 13
	facility.build(self, layout, materials)
	facility.root.translation = facility_offset
	facility.root.visible = false
	# Room-level culling: only the chunks in front of the camera get drawn.
	light_budget = LightBudget.new()
	light_budget.name = "LightBudget"
	add_child(light_budget)
	light_budget.setup(player, facility.lamps)
	culler = Culler.new()
	culler.name = "Culler"
	culler.facility_root = facility.root
	culler.chunks = facility.compute_chunk_bounds()
	culler.camera = player.camera
	add_child(culler)
	facility.connect("exit_used", self, "_on_facility_exit")
	facility_events = FacilityEvents.new()
	facility_events.name = "FacilityEvents"
	add_child(facility_events)
	facility_events.setup(self, facility, GameState.seed_base + index * 31 + 7)
	_spawn_scrap(moon)
	_spawn_monsters()
	_env.fog_color = moon["fog"]
	_env.background_color = moon["sky"] * 1.6
	_set_ambient(0.60)
	_sun.light_energy = 0.45
	phase = "landed"
	player_inside = true
	player.teleport(ship.spawn_point, Vector3(0, 0, 1))
	player.surface_type = "metal"
	if GameState.equipment_count("battery") > 0:
		GameState.use_equipment("battery")
		player.recharge_battery(Consts.FLASHLIGHT_MAX_BATTERY)
	AudioDirector.set_ambient("amb_ship", 2.0, -12.0)
	hud.set_moon(String(moon["name"]))
	hud.set_location("SHIP - LANDED")
	notify("Landed on %s. Facility entrance is 34 m out." % String(moon["name"]))

func enter_facility(via_fire: bool) -> void:
	if phase != "landed":
		return
	surface.root.visible = false
	facility.root.visible = true
	_set_ambient(1.0)
	_start_ambience()
	# The bed runs under everything for the whole run; the tension layer rides
	# on top of it and follows how close the crew is to trouble.
	AudioDirector.start_layers()
	# The air inside is thicker than the surface: shorter fog, darker tint.
	var moon: Dictionary = MoonDefs.get_moon(moon_index)
	_env.fog_depth_begin = 1.5
	_env.fog_depth_end = min(38.0, Settings.fog_distance())
	_env.fog_color = (moon["fog"] as Color).darkened(0.35)
	# Spawn just inside the door, pushed into the room it opens onto, so the
	# player never starts inside the doorway mesh or an adjacent wall.
	var door_local: Vector3 = facility.exit_world if via_fire else facility.entrance_world
	var best_dir = Vector3(0, 0, 1) if not via_fire else Vector3(0, 0, -1)
	var best_d = 1e9
	for rc in facility.room_centres:
		var d: float = (rc["pos"] as Vector3).distance_to(door_local)
		if d < best_d:
			best_d = d
			best_dir = ((rc["pos"] as Vector3) - door_local).normalized()
	var target: Vector3 = facility_offset + door_local + best_dir * 1.8
	player.teleport(target, best_dir)
	player.surface_type = "concrete"
	phase = "facility"
	_set_monsters_active(true)
	AudioDirector.set_ambient("amb_facility", 3.0, -10.0)
	hud.set_location("FACILITY")
	AudioDirector.play_at("door_close", player.global_transform.origin, -6.0)

func leave_facility(via_fire: bool) -> void:
	if phase != "facility":
		return
	facility.root.visible = false
	surface.root.visible = true
	_stop_ambience()
	var moon: Dictionary = MoonDefs.get_moon(moon_index)
	_env.fog_color = moon["fog"]
	_env.fog_depth_begin = 5.0
	_env.fog_depth_end = Settings.fog_distance()
	_set_ambient(0.60)
	var pos: Vector3 = surface.fire_exit_position if via_fire else surface.airlock_position + Vector3(0, 0, 5.0)
	player.teleport(pos, Vector3(0, 0, 1))
	player.surface_type = "dirt"
	phase = "landed"
	_set_monsters_active(false)
	AudioDirector.set_ambient("amb_wind", 3.0, -14.0)
	hud.set_location("SURFACE")

func toggle_ship_door() -> void:
	if player_inside:
		player_inside = false
		player.teleport(surface.ship_door_outside, Vector3(0, 0, 1))
		player.surface_type = "dirt"
		hud.set_location("SURFACE")
		AudioDirector.set_ambient("amb_wind", 2.5, -14.0)
	else:
		player_inside = true
		player.teleport(ship.spawn_point, Vector3(0, 0, 1))
		player.surface_type = "metal"
		hud.set_location("SHIP - LANDED")
		AudioDirector.set_ambient("amb_ship", 2.0, -12.0)
	AudioDirector.play_at("door_open", player.global_transform.origin, -6.0)

func deposit_held() -> void:
	if player.held_item == null:
		return
	var item = player.held_item
	player.held_item = null
	player.emit_signal("held_changed", null)
	var data: Dictionary = item.as_dict()
	GameState.deposit_scrap(data)
	AudioDirector.play_at("cash", player.global_transform.origin, -8.0, 1.2)
	notify("Deposited %s (%d cr)" % [String(data["name"]), int(data["value"])])
	# Take it out of the level the same way a pickup does, so the item leaves
	# scrap_items instead of sitting there as a freed instance.
	on_scrap_taken(item)

func sell_scrap() -> int:
	var value = GameState.sell_all()
	if value > 0:
		AudioDirector.play("cash", -6.0, 1.0)
		notify("Sold scrap for %d credits" % value)
	else:
		AudioDirector.play("error_beep", -8.0)
	return value

func end_day() -> Dictionary:
	close_terminal()
	var report: Dictionary = GameState.end_landing()
	_clear_world()
	phase = "orbit"
	player_inside = true
	player.teleport(ship.spawn_point, Vector3(0, 0, 1))
	player.surface_type = "metal"
	_env.fog_color = Color(0.05, 0.06, 0.07)
	_env.background_color = Color(0.06, 0.07, 0.09)
	AudioDirector.set_ambient("amb_ship", 2.0, -12.0)
	var cs = get_tree().current_scene
	if cs != null and cs.name == "World":
		_log_boot()
	hud.set_location("SHIP - ORBIT")
	hud.set_moon("-")
	_setup_net()
	set_hud_hidden(true)
	report_ui.show_report(report)
	return report

func notify(text: String) -> void:
	if hud != null:
		hud.notify(text)

# A full-screen panel owns the screen while it is open. The HUD is a separate
# CanvasLayer above the panel's dim layer, so it stayed at full brightness over a
# dimmed screen and its top-left text ran under the panel edge. Hide it while a
# panel is open, restore it on close.
func set_hud_hidden(hide: bool) -> void:
	if hud != null:
		hud.visible = not hide

# --- spawning --------------------------------------------------------------

func _spawn_scrap(moon: Dictionary) -> void:
	scrap_items = []
	if facility == null:
		return
	var richness = float(moon["richness"])
	for point in facility.loot_points:
		var entry: Dictionary = ScrapDatabase.random_type(_spawn_rng, richness)
		var value = ScrapDatabase.value_of(entry, _spawn_rng)
		var item = RigidBody.new()
		item.name = "Scrap_" + String(entry["id"])
		item.set_script(load("res://scripts/items/ScrapItem.gd"))
		item.translation = point + facility_offset + Vector3(0, 0.35, 0)
		add_child(item)
		item.setup(entry, value)
		item.net_id = scrap_items.size()
		item.world_ref = self
		scrap_items.append(item)

# Loot is spawned from the shared seed on every machine, so an item's index is
# the same everywhere. One salvager taking it removes it for the whole crew.
func on_scrap_taken(item) -> void:
	if item == null or not is_instance_valid(item):
		return
	var id = int(item.net_id)
	_remove_scrap(id)
	if not Net.active():
		return
	if Net.is_host:
		Net.announce_scrap_taken(id)
	else:
		Net.rpc_id(1, "net_scrap_taken", id)

func net_remove_scrap(id: int) -> void:
	_remove_scrap(id)

func _remove_scrap(id: int) -> void:
	for s in scrap_items:
		if is_instance_valid(s) and int(s.net_id) == id:
			s.queue_free()
			scrap_items.erase(s)
			return

func _spawn_monsters() -> void:
	monsters = []
	if facility == null:
		return
	var roster: Array = MoonDefs.monster_roster(moon_index)
	if roster.empty():
		roster = ["stalker"]
	var count = 0
	for point in facility.monster_points:
		var key = String(roster[count % roster.size()])
		spawn_monster_at(key, point + facility_offset + Vector3(0, 0.1, 0), count, facility.monster_points.size())
		count += 1

# One monster, built exactly the way the facility builds them, so test scenes
# spawn a monster through the same path the game uses instead of hand-adding a
# node to the tree. (Measured: this does not by itself change the doubled
# physics call rate seen in the headless container; that is the container, not
# the spawn path.)
func spawn_monster_at(key: String, pos: Vector3, stagger_index: int = 0, stagger_count: int = 1) -> Node:
	var monster = KinematicBody.new()
	monster.name = "%s%d" % [key.capitalize(), monsters.size()]
	monster.set_script(load(String(MONSTER_SCRIPTS.get(key, MONSTER_SCRIPTS["stalker"]))))
	monster.translation = pos
	add_child(monster)
	monster.setup(self, facility.nav if facility != null else null, facility_offset)
	# Stagger the think ticks so a room full of monsters does not all think on
	# the same frame.
	monster.think_timer = Consts.AI_TICK_INTERVAL * (float(stagger_index) / float(max(1, stagger_count)))
	monster.active = false
	monster.visible = false
	monster.add_presence_loop()
	monsters.append(monster)
	return monster

func _start_ambience() -> void:
	if ambience == null:
		ambience = load("res://scripts/world/AmbientDirector.gd").new()
		ambience.name = "Ambience"
		add_child(ambience)
	ambience.world = self
	ambience.nav = facility.nav if facility != null else null
	ambience.offset = facility_offset
	ambience.timer = rand_range(4.0, 9.0)
	ambience.active = true

func _stop_ambience() -> void:
	if ambience != null:
		ambience.active = false

func _set_monsters_active(active: bool) -> void:
	for m in monsters:
		if is_instance_valid(m):
			m.active = active
			m.visible = active

func _clear_world() -> void:
	for m in monsters:
		if is_instance_valid(m):
			m.queue_free()
	monsters = []
	for s in scrap_items:
		if is_instance_valid(s):
			s.queue_free()
	scrap_items = []
	if facility != null:
		facility.root.queue_free()
		facility = null
	if light_budget != null:
		light_budget.queue_free()
		light_budget = null
	if surface != null:
		surface.root.queue_free()
		surface = null

func _on_facility_exit(via_fire: bool) -> void:
	leave_facility(via_fire)

func _on_noise(pos: Vector3, loudness: float) -> void:
	for m in monsters:
		if is_instance_valid(m) and m.active:
			m.hear_noise(pos, loudness)

func _on_player_died() -> void:
	GameState.deaths += 1
	GameState.set_phase(GameState.Phase.DEAD)
	set_hud_hidden(true)
	report_ui.show_death()

# --- per-frame -------------------------------------------------------------

func _process(delta):
	if player == null:
		return
	_sync_sun_shadow()
	if Input.is_action_just_pressed("pause") and not report_ui.is_open and not terminal_ui.is_open:
		if pause_menu.is_open:
			pause_menu.close()
		else:
			pause_menu.open()
	if hud != null and Settings.show_fps:
		hud.set_fps(Engine.get_frames_per_second())
	# Tension: quota progress plus the nearest active monster. No timer, no sting.
	var tension = 0.0
	if GameState.quota > 0:
		tension = max(tension, 0.55 * clamp(float(GameState.credits) / float(GameState.quota), 0.0, 1.0))
	if facility_active():
		var nearest = 1.0e9
		for m in monsters:
			if m == null or not m.active:
				continue
			var d = m.global_transform.origin.distance_to(player.global_transform.origin)
			if d < nearest:
				nearest = d
		if nearest < 26.0:
			tension = max(tension, clamp(1.0 - nearest / 26.0, 0.0, 1.0))
	AudioDirector.set_tension(tension)

func facility_active() -> bool:
	return phase == "facility"
