extends Node

const MoonDefs = preload("res://scripts/world/MoonDefs.gd")
const NavGrid = preload("res://scripts/world/NavGrid.gd")
const FacilityBuilder = preload("res://scripts/world/FacilityBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
const FacilityGenerator = preload("res://scripts/world/FacilityGenerator.gd")
const ScrapDatabase = preload("res://scripts/items/ScrapDatabase.gd")
# Headless test suite. Run with:
#   godot --no-window --audio-driver Dummy --path . res://tests/TestRunner.tscn
# Prints one line per check and exits non-zero if anything failed.

var passed = 0
var failed = 0
var failures = []
var started_ms = 0

func _ready():
	started_ms = OS.get_ticks_msec()
	var guard = Timer.new()
	guard.wait_time = 100.0
	guard.one_shot = true
	guard.connect("timeout", self, "_on_guard_timeout")
	add_child(guard)
	guard.start()
	call_deferred("_run")

func _on_guard_timeout():
	print("TIMEOUT: test suite exceeded its time budget")
	OS.exit_code = 2
	get_tree().quit(2)

func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		failures.append(label)
		print("  FAIL  ", label)

func _run():
	print("== VOIDSHIFT test suite ==")
	yield(get_tree(), "idle_frame")
	_test_facility_generation()
	yield(get_tree(), "idle_frame")
	_test_navigation()
	_test_scrap_database()
	_test_economy()
	_test_settings()
	_test_audio()
	_test_dread()
	_test_attack_table()
	yield(_test_facility_build(), "completed")
	yield(_test_world_integration(), "completed")
	yield(_test_player_physics(), "completed")
	var elapsed = OS.get_ticks_msec() - started_ms
	print("")
	yield(_test_equipment(), "completed")
	yield(_test_new_monsters(), "completed")
	yield(_test_culling(), "completed")
	print("passed: %d   failed: %d   time: %d ms" % [passed, failed, elapsed])
	if failed > 0:
		print("failures:")
		for f in failures:
			print("  - ", f)
		OS.exit_code = 1
	else:
		print("ALL CHECKS PASSED")
		OS.exit_code = 0
	get_tree().quit(OS.exit_code)

func _test_facility_generation():
	print("[facility]")
	var gen = FacilityGenerator.new()
	var seeds = 40
	var ok = 0
	var total_rooms = 0
	var total_loot = 0
	var total_doors = 0
	var max_tris = 0
	var min_loot = 999
	for i in range(seeds):
		var layout = gen.generate(1000 + i * 37, MoonDefs.generator_params(i % 3))
		if layout.empty():
			continue
		var problems = gen.validate(layout)
		if problems.empty():
			ok += 1
		var rooms: Array = layout["levels"][0]["rooms"]
		total_rooms += rooms.size()
		total_loot += int(layout["loot_flat"].size())
		total_doors += int(layout["levels"][0]["doors"].size())
		min_loot = min(min_loot, int(layout["loot_flat"].size()))
		# entrance and fire exit must not be the same cell
		if layout["entrance_cell"] == layout["exit_cell"]:
			check(false, "entrance equals fire exit (seed %d)" % i)
	check(ok == seeds, "all %d generated layouts validate (%d ok)" % [seeds, ok])
	check(total_rooms / seeds >= 5, "average rooms per facility >= 5 (got %.1f)" % (float(total_rooms) / seeds))
	check(total_doors / seeds >= 4, "average doors per facility >= 4 (got %.1f)" % (float(total_doors) / seeds))
	check(min_loot >= 6, "every facility has at least 6 scrap items (min %d)" % min_loot)
	print("  layouts ok: %d/%d  rooms/facility %.1f  loot/facility %.1f  doors/facility %.1f" % [ok, seeds, float(total_rooms) / seeds, float(total_loot) / seeds, float(total_doors) / seeds])

func _test_navigation():
	print("[navigation]")
	var gen = FacilityGenerator.new()
	var checked = 0
	var unreachable = 0
	for i in range(10):
		var layout = gen.generate(5000 + i * 91, MoonDefs.generator_params(i % 3))
		if layout.empty():
			continue
		var nav = NavGrid.new()
		nav.build(layout)
		var start: Vector3 = nav.cell_to_world(0, layout["entrance_cell"])
		for level_data in layout["levels"]:
			for room in level_data["rooms"]:
				var c = Vector2(int(room["x"]) + int(room["w"]) * 0.5, int(room["y"]) + int(room["h"]) * 0.5)
				var target: Vector3 = nav.cell_to_world(int(level_data["index"]), c)
				var path: Array = nav.find_path(start, target)
				checked += 1
				if path.size() < 2:
					unreachable += 1
	check(checked > 100, "checked at least 100 room paths (%d)" % checked)
	check(unreachable == 0, "every room centre reachable by A* (%d unreachable of %d)" % [unreachable, checked])
	print("  paths checked: %d  unreachable: %d" % [checked, unreachable])

func _test_scrap_database():
	print("[scrap]")
	var bad = 0
	for entry in ScrapDatabase.TYPES:
		if int(entry["min"]) <= 0 or int(entry["max"]) < int(entry["min"]):
			bad += 1
		if float(entry["weight"]) <= 0.0:
			bad += 1
		if bool(entry["two_handed"]) and float(entry["weight"]) < 12.0:
			bad += 1
	check(bad == 0, "scrap table sane (bad entries: %d)" % bad)
	check(ScrapDatabase.TYPES.size() >= 10, "at least 10 scrap types (%d)" % ScrapDatabase.TYPES.size())
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	var total = 0
	for i in range(500):
		var e: Dictionary = ScrapDatabase.random_type(rng, 1.0)
		total += ScrapDatabase.value_of(e, rng)
	var avg = float(total) / 500.0
	check(avg > 25.0 and avg < 90.0, "average scrap value in a sane band (%.1f cr)" % avg)
	print("  scrap types: %d  average value: %.1f cr" % [ScrapDatabase.TYPES.size(), avg])

func _test_economy():
	print("[economy]")
	GameState.start_new_run()
	check(GameState.credits == Consts.STARTING_CREDITS, "run starts with starting credits")
	check(GameState.days_left == Consts.DAYS_PER_CYCLE, "run starts with %d days" % Consts.DAYS_PER_CYCLE)
	GameState.deposit_scrap({"id": "test", "name": "Test Scrap", "value": 50, "weight": 3.0})
	check(GameState.ship_value() == 50, "deposit raises hold value")
	var sold = GameState.sell_all()
	check(sold == 50, "selling returns hold value")
	check(GameState.sold_this_cycle == 50, "sold counts toward the quota")
	check(GameState.ship_scrap.size() == 0, "hold empties after selling")
	# quota fail path
	GameState.days_left = 1
	var report = GameState.end_landing()
	check(bool(report["terminated"]), "missing the quota at deadline terminates the contract")
	# quota pass path
	GameState.start_new_run()
	GameState.deposit_scrap({"id": "x", "name": "X", "value": GameState.quota, "weight": 1.0})
	GameState.sell_all()
	GameState.days_left = 1
	var report2 = GameState.end_landing()
	check(bool(report2["cycle_complete"]), "meeting the quota advances the cycle")
	check(GameState.cycle == 2, "cycle counter advances")
	check(GameState.quota > Consts.STARTING_QUOTA, "quota grows next cycle")
	# spending
	GameState.start_new_run()
	var before = GameState.credits
	check(GameState.spend(10), "spend succeeds within balance")
	check(GameState.credits == before - 10, "spend deducts credits")
	check(not GameState.spend(999999), "spend refuses when broke")
	print("  economy checks done")

func _test_settings():
	print("[settings]")
	Settings.mouse_sensitivity = 0.37
	Settings.shadows = 2
	Settings.master_volume = 0.42
	Settings.save_settings()
	check(File.new().file_exists(Settings.PATH), "settings file written to user://")
	Settings.mouse_sensitivity = 0.1
	Settings.shadows = 0
	Settings.master_volume = 1.0
	var loaded = Settings.load_settings()
	check(loaded, "settings file reloads")
	check(abs(Settings.mouse_sensitivity - 0.37) < 0.001, "sensitivity round-trips")
	check(Settings.shadows == 2, "shadow quality round-trips")
	check(abs(Settings.master_volume - 0.42) < 0.001, "master volume round-trips")
	check(InputMap.has_action("interact"), "input actions registered")
	check(InputMap.get_action_list("interact").size() > 0, "interact key bound")
	print("  settings path: %s" % Settings.PATH)

func _test_audio():
	print("[audio]")
	var missing = []
	var required = ["amb_ship", "amb_wind", "amb_facility", "step_concrete_1", "step_metal_1", "step_dirt_1",
		"pickup", "drop", "door_open", "door_close", "monster_growl_1", "monster_scream", "hurt_1",
		"ui_click", "ui_confirm", "beep", "error_beep", "cash", "flashlight_click", "alarm"]
	for key in required:
		if not AudioDirector.has_sound(key):
			missing.append(key)
	check(missing.empty(), "all required sounds loaded (missing: %s)" % str(missing))
	check(AudioDirector.sound_count() >= 30, "sound library has 30+ entries (%d)" % AudioDirector.sound_count())
	var windup = AudioDirector.stream_for("monster_windup")
	check(windup != null, "windup warning sound loaded")
	if windup != null:
		var wl = windup.get_length()
		check(wl > 0.35 and wl < 0.75, "windup warning is a short one-shot (%.2fs)" % wl)
	print("  sounds loaded: %d" % AudioDirector.sound_count())

func _test_dread():
	var Crawler = load("res://scripts/ai/Crawler.gd")
	var Watcher = load("res://scripts/ai/Watcher.gd")
	var Lurker = load("res://scripts/ai/Lurker.gd")
	check(Crawler != null and Watcher != null and Lurker != null, "every monster script loads")
	var c = KinematicBody.new()
	c.set_script(Crawler)
	var w = KinematicBody.new()
	w.set_script(Watcher)
	var l = KinematicBody.new()
	l.set_script(Lurker)
	add_child(c)
	add_child(w)
	add_child(l)
	check(c.chase_speed > 5.0, "crawler is the fastest chaser")
	check(w.sight_range >= 28.0, "watcher has the longest sight")
	check(w.home_set, "watcher remembers its post")
	check(l.wake_radius > 0.0 and l.chase_speed > 4.0, "lurker wakes close and chases hard")
	check(c.attack_damage < w.attack_damage, "sentries hit harder than crawlers")
	check(c.hearing_multiplier > 3.0, "crawler hunts by sound")
	check(MoonDefs.monster_roster(0).size() == 1 and MoonDefs.monster_roster(2).size() == 6, "moon rosters differ in size (1, 3, 6)")
	var amb = load("res://scripts/world/AmbientDirector.gd").new()
	add_child(amb)
	check(amb.EVENTS.size() >= 6, "ambient event table is populated")
	check(not amb.active, "ambience stays off until the facility is entered")
	c.queue_free()
	w.queue_free()
	l.queue_free()
	amb.queue_free()

func _test_facility_build() -> void:
	print("[facility build]")
	var gen = FacilityGenerator.new()
	var layout = gen.generate(20261208, MoonDefs.generator_params(2))
	check(not layout.empty(), "large facility layout generated")
	var holder = Spatial.new()
	add_child(holder)
	var builder = FacilityBuilder.new()
	builder.build(holder, layout, MaterialLibrary.new())
	check(builder.root != null, "facility root created")
	check(builder.doors.size() >= 4, "doors built (%d)" % builder.doors.size())
	check(builder.loot_points.size() >= 6, "loot points produced (%d)" % builder.loot_points.size())
	check(builder.monster_points.size() >= 1, "monster spawn points produced (%d)" % builder.monster_points.size())
	check(builder.triangles > 4000, "geometry is non-trivial (%d triangles)" % builder.triangles)
	var path: Array = builder.nav.find_path(builder.entrance_world, builder.exit_world)
	check(path.size() >= 2, "entrance to fire exit path exists (%d waypoints)" % path.size())
	var mesh_count = 0
	for child in builder.root.get_children():
		if child is Spatial:
			for sub in child.get_children():
				if sub is MeshInstance:
					mesh_count += 1
	check(mesh_count >= 1, "batched mesh instances present (%d)" % mesh_count)
	print("  triangles: %d  doors: %d  loot: %d  monsters: %d  batches: %d" % [builder.triangles, builder.doors.size(), builder.loot_points.size(), builder.monster_points.size(), mesh_count])
	holder.queue_free()
	yield(get_tree(), "idle_frame")

func _test_world_integration() -> void:
	print("[world integration]")
	var world_scene = load("res://scenes/World.tscn")
	check(world_scene != null, "World scene loads")
	var world = world_scene.instance()
	add_child(world)
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	check(world.player != null, "player spawned")
	check(world.phase == "orbit", "world starts in orbit")
	check(world.hud != null, "HUD built")
	world.launch(0)
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	check(world.phase == "landed", "launch puts the crew on the surface")
	check(world.facility != null, "facility built on landing")
	check(world.scrap_items.size() >= 6, "scrap spawned in the facility (%d)" % world.scrap_items.size())
	check(world.monsters.size() >= 1, "monster spawned (%d)" % world.monsters.size())
	world.enter_facility(false)
	yield(get_tree(), "idle_frame")
	check(world.phase == "facility", "crew can enter the facility")
	var ppos: Vector3 = world.player.global_transform.origin
	check(ppos.x > 900.0, "player teleported into facility space (x=%.1f)" % ppos.x)
	check(world.monsters[0].active, "monsters activate inside the facility")
	world.leave_facility(false)
	yield(get_tree(), "idle_frame")
	check(world.phase == "landed", "crew can leave the facility")
	check(not world.monsters[0].active, "monsters stand down outside")
	# deposit + sell through the world API
	world.player.pick_up(world.scrap_items[0])
	yield(get_tree(), "idle_frame")
	check(world.player.held_item != null, "player can carry scrap")
	var value_before = GameState.ship_value()
	world.deposit_held()
	check(GameState.ship_value() > value_before, "depositing scrap fills the ship hold")
	var credits_before = GameState.credits
	world.sell_scrap()
	check(GameState.credits > credits_before, "selling scrap pays credits")
	var report: Dictionary = world.end_day()
	check(GameState.days_left == Consts.DAYS_PER_CYCLE - 1, "ending the day burns one day")
	check(world.phase == "orbit", "end of day returns the ship to orbit")
	get_tree().paused = false
	world.queue_free()
	yield(get_tree(), "idle_frame")

func _test_player_physics() -> void:
	print("[player]")
	var holder = Spatial.new()
	add_child(holder)
	var floor_body = StaticBody.new()
	floor_body.collision_layer = 1
	var fshape = CollisionShape.new()
	var fbox = BoxShape.new()
	fbox.extents = Vector3(20, 0.5, 20)
	fshape.shape = fbox
	fshape.translation = Vector3(0, -0.5, 0)
	floor_body.add_child(fshape)
	holder.add_child(floor_body)
	var player = KinematicBody.new()
	player.set_script(load("res://scripts/player/Player.gd"))
	player.translation = Vector3(0, 1.0, 0)
	holder.add_child(player)
	for i in range(40):
		yield(get_tree(), "physics_frame")
	var shape_ext = player.collider.shape.extents
	print("  probe: y=%.3f collider_y=%.3f half_h=%.3f radius=%.3f on_floor=%s" % [player.global_transform.origin.y, player.collider.translation.y, shape_ext.y, shape_ext.x, str(player.is_on_floor())])
	check(player.is_on_floor(), "player lands on the floor")
	check(abs(player.global_transform.origin.y - 0.0) < 0.35, "player stands at floor height (y=%.2f)" % player.global_transform.origin.y)
	# flashlight drain
	var b0: float = player.battery
	player.set_flashlight(true)
	for i in range(60):
		yield(get_tree(), "physics_frame")
	check(player.battery < b0, "flashlight drains battery (%.2f -> %.2f)" % [b0, player.battery])
	player.recharge_battery(100.0)
	check(player.battery >= Consts.FLASHLIGHT_MAX_BATTERY - 0.01, "charging station refills the battery")
	# damage and death
	player.take_damage(60.0)
	check(player.health < Consts.MAX_HEALTH, "damage reduces health")
	var died = false
	player.connect("died", self, "_on_test_died")
	# The 0.5 s hit-invuln window is real game behaviour; wait it out so this
	# check tests lethal damage and not the window.
	player._invuln = 0.0
	player.take_damage(200.0)
	check(player.dead, "lethal damage kills the player")
	holder.queue_free()
	yield(get_tree(), "idle_frame")

func _on_test_died():
	pass

func _test_equipment() -> void:
	print("-- equipment")
	var holder = Spatial.new()
	add_child(holder)
	var player = load("res://scripts/player/Player.gd").new()
	holder.add_child(player)
	for i in range(6):
		yield(get_tree(), "physics_frame")
	var hp0: float = player.health
	player.take_damage(40.0)
	var bare_loss: float = hp0 - player.health
	check(abs(bare_loss - 40.0) < 0.6, "bare damage takes the full amount (%.1f)" % bare_loss)
	GameState.add_equipment("armor", 1)
	player._invuln = 0.0
	var hp1: float = player.health
	player.take_damage(40.0)
	var suited_loss: float = hp1 - player.health
	check(abs(suited_loss - 26.0) < 0.7, "protective gear cuts 40 damage to 65%% (%.1f)" % suited_loss)
	var voice = load("res://scripts/net/VoiceChat.gd").new()
	holder.add_child(voice)
	check(voice.falloff_db(40.0) <= -60.0, "voice is silent at 40 m without a radio (%.1f dB)" % voice.falloff_db(40.0))
	voice.radio_boost = true
	check(abs(voice.playback_db(40.0)) < 0.01, "walkie-talkie plays a 40 m voice at full volume (%.1f dB)" % voice.playback_db(40.0))
	# Shovel and stun device hit the real monster stun path.
	var mon = load("res://scripts/ai/MonsterBase.gd").new()
	holder.add_child(mon)
	mon.active = false
	GameState.add_equipment("shovel", 1)
	player.world = {"monsters": [mon]}
	player.attack_cooldown = 0.0
	var st0: float = player.stamina
	mon.stun_time = 0.0
	mon.global_transform.origin = player.global_transform.origin + (-player.camera.global_transform.basis.z) * 1.5
	player.try_attack()
	check(mon.stun_time > 2.0, "a shovel swing stuns a monster in front (%.2f s)" % mon.stun_time)
	check(player.stamina < st0, "a shovel swing costs stamina (%.1f -> %.1f)" % [st0, player.stamina])
	GameState.use_equipment("shovel")
	GameState.add_equipment("stun", 2)
	check(GameState.equipment_count("stun") == 2, "the stun device comes with two charges")
	mon.stun_time = 0.0
	player.attack_cooldown = 0.0
	mon.global_transform.origin = player.global_transform.origin + Vector3(4, 0, 0)
	player.try_attack()
	check(mon.stun_time > 3.5, "the stun device drops a monster 4 m away for 4 s (%.2f s)" % mon.stun_time)
	check(GameState.equipment_count("stun") == 1, "the stun device spends a charge")
	player.recharge_battery(10.0)
	check(GameState.equipment_count("stun") == 2, "the ship charger tops the stun device back up")
	GameState.use_equipment("stun")
	GameState.add_equipment("lockpick", 1)
	var door = load("res://scripts/world/Door.gd").new()
	holder.add_child(door)
	door.locked = true
	player._focus = door
	player.lockpick_override = true
	player._handle_lockpick(1.0)
	check(door.locked, "a locked door stays locked partway through the pick")
	player._handle_lockpick(1.0)
	player._handle_lockpick(1.0)
	check(not door.locked, "holding the lockpicker opens a locked door after 2.5 s")
	player.lockpick_override = false
	player._focus = null
	GameState.use_equipment("lockpick")
	var HUD = load("res://scripts/ui/HUD.gd")
	check(HUD.radar_bearing(Vector3(0, 0, -5)) == "AHEAD", "radar reads a monster in front as AHEAD")
	check(HUD.radar_bearing(Vector3(6, 0, 1)) == "RIGHT", "radar reads a monster to the side as RIGHT")
	check(HUD.radar_bearing(Vector3(0, 0, 7)) == "BEHIND", "radar reads a monster behind as BEHIND")
	GameState.use_equipment("armor")
	check(GameState.equipment_count("armor") == 0, "protective gear can be removed again")
	holder.queue_free()
	yield(get_tree(), "idle_frame")

func _test_new_monsters() -> void:
	print("-- mimic and brute")
	var holder = Spatial.new()
	add_child(holder)
	var mimic = load("res://scripts/ai/Mimic.gd").new()
	holder.add_child(mimic)
	check(not mimic.revealed, "the mimic starts disguised as scrap")
	check(not mimic._body.visible, "the mimic body is hidden while it is disguised")
	mimic.reveal()
	check(mimic.revealed, "the mimic reveals into a monster")
	check(mimic._body.visible and not mimic._disguise.visible, "revealing swaps the disguise for the body")
	check(mimic.chase_speed > mimic.move_speed, "the mimic moves faster once it is out")
	var brute = load("res://scripts/ai/Brute.gd").new()
	holder.add_child(brute)
	check(brute.attack_damage > 50.0, "the brute hits harder than the rest (%.0f damage)" % brute.attack_damage)
	check(brute.chase_speed > brute.move_speed * 4.0, "the brute is slow on patrol and fast once it has you (%.2f -> %.2f)" % [brute.move_speed, brute.chase_speed])
	var roster = MoonDefs.monster_roster(1)
	check(roster.has("mimic"), "the second moon carries a mimic")
	var roster3 = MoonDefs.monster_roster(2)
	check(roster3.has("brute") and roster3.has("mimic"), "the third moon carries a brute and a mimic")
	holder.queue_free()
	yield(get_tree(), "idle_frame")

func _test_culling() -> void:
	print("-- culling")
	var holder = Spatial.new()
	add_child(holder)
	var gen = FacilityGenerator.new()
	var layout = gen.generate(1234, MoonDefs.generator_params(2))
	var builder = FacilityBuilder.new()
	builder.rng.seed = 99
	builder.build(holder, layout, MaterialLibrary.new())
	check(builder.chunks.size() > 1, "the facility is merged into %d chunks" % builder.chunks.size())
	var bounds = builder.compute_chunk_bounds()
	check(bounds.size() == builder.chunks.size(), "every chunk has bounds to test (%d)" % bounds.size())
	var cam = Camera.new()
	holder.add_child(cam)
	cam.translation = Vector3(0, 1.5, 0)
	for i in range(2):
		yield(get_tree(), "idle_frame")
	var culler = load("res://scripts/world/Culler.gd").new()
	holder.add_child(culler)
	culler.camera = cam
	var cam_pos: Vector3 = cam.global_transform.origin
	var view: Vector2 = cam.get_viewport().size
	var front = AABB(Vector3(-2, 0, -12), Vector3(4, 3, 4))
	var behind = AABB(Vector3(-2, 0, 12), Vector3(4, 3, 4))
	check(culler.box_visible(front, cam_pos, view), "a chunk in front of the camera is drawn")
	check(not culler.box_visible(behind, cam_pos, view), "a chunk behind the camera is culled")
	check(culler.box_visible(AABB(cam_pos - Vector3(1, 1, 1), Vector3(2, 2, 2)), cam_pos, view), "the chunk the camera stands in is drawn")
	holder.queue_free()
	yield(get_tree(), "idle_frame")

# Time to kill a full-health player with one monster and nothing else: the
# windup of the first swing, then every following swing after its recovery.
# Species that hit hard enough to need only two swings kill fastest, which is
# why the heavy ones carry a longer recovery.
func _test_attack_table():
	print("[attack table]")
	var names = ["Stalker", "Watcher", "Brute", "Crawler", "Lurker", "Mimic"]
	var bad = []
	for nm in names:
		var b = KinematicBody.new()
		b.set_script(load("res://scripts/ai/%s.gd" % nm))
		add_child(b)
		var hits = int(ceil(100.0 / b.attack_damage))
		var ttk = b.attack_windup + float(hits - 1) * (b.attack_cooldown_time + b.attack_windup)
		print("  %-8s damage=%.0f range=%.2f windup=%.2f cooldown=%.2f hits=%d ttk=%.2fs" % [
			nm, b.attack_damage, b.attack_range, b.attack_windup, b.attack_cooldown_time, hits, ttk])
		if ttk < 4.0:
			bad.append("%s %.2fs" % [nm, ttk])
		b.queue_free()
	check(bad.empty(), "no species kills a 100 health player in under 4s alone (%s)" % str(bad))
