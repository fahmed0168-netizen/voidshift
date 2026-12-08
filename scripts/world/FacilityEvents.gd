extends Node
# The facility is not a diorama. It loses power, slams doors, bursts pipes and
# drops pieces of itself while you are inside. The structural events leave
# debris behind for the rest of the run, so a room is never quite the same
# shape twice.

const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")

var world = null
var facility = null
var rng = RandomNumberGenerator.new()
var elapsed = 0.0
var next_at = 12.0
var dead_lamps = []
var debris = []

func setup(world_ref, facility_ref, seed_value: int) -> void:
	world = world_ref
	facility = facility_ref
	rng.seed = seed_value
	next_at = rng.randf_range(9.0, 16.0)

func _process(delta):
	if world == null or facility == null:
		return
	elapsed += delta
	var still = []
	for item in dead_lamps:
		if elapsed >= float(item["until"]):
			var lamp = item["lamp"]
			if is_instance_valid(lamp):
				lamp.base_energy = float(item["energy"])
				lamp.light_energy = float(item["energy"])
		else:
			still.append(item)
	dead_lamps = still
	if elapsed >= next_at:
		next_at = elapsed + rng.randf_range(11.0, 21.0)
		_fire()

func _fire() -> void:
	var roll = rng.randf()
	if roll < 0.38:
		_blackout()
	elif roll < 0.60:
		_door_slam()
	elif roll < 0.80:
		_pipe_burst()
	else:
		_collapse()

# Room centres are in facility-local space; audio needs world space.
func _room_centre_local() -> Vector3:
	var rooms = facility.room_centres
	if rooms.empty():
		return Vector3.ZERO
	var room = rooms[rng.randi() % rooms.size()]
	if room is Dictionary:
		return room["pos"]
	return Vector3.ZERO

func _room_centre_world() -> Vector3:
	if facility.root == null:
		return Vector3.ZERO
	return facility.root.to_global(_room_centre_local())

func _kill_lamp(lamp, seconds_min: float, seconds_max: float) -> void:
	if lamp == null or not is_instance_valid(lamp):
		return
	var energy = float(lamp.base_energy)
	lamp.base_energy = 0.0
	lamp.light_energy = 0.0
	dead_lamps.append({"lamp": lamp, "energy": energy, "until": elapsed + rng.randf_range(seconds_min, seconds_max)})

func _blackout() -> void:
	if facility.lamps.empty():
		return
	var count = 1 + rng.randi() % 3
	for i in range(count):
		_kill_lamp(facility.lamps[rng.randi() % facility.lamps.size()], 7.0, 15.0)
	AudioDirector.play_at("clank_1", _room_centre_world(), -8.0)

func _door_slam() -> void:
	if facility.doors.empty():
		return
	var door = facility.doors[rng.randi() % facility.doors.size()]
	if door == null or not is_instance_valid(door):
		return
	door.toggle()
	var at = _room_centre_world()
	if door is Spatial:
		at = door.global_transform.origin
	AudioDirector.play_at("door_close", at, -3.0)

func _pipe_burst() -> void:
	var local = _room_centre_local()
	var at = _room_centre_world()
	AudioDirector.play_at("machine_1", at, -6.0)
	AudioDirector.play_at("drip_1", at, -4.0)
	# The burst takes the nearest lamp with it.
	var best = null
	var best_d = 1e9
	for lamp in facility.lamps:
		if not is_instance_valid(lamp):
			continue
		var d = lamp.translation.distance_to(local)
		if d < best_d:
			best_d = d
			best = lamp
	if best != null and best_d < 14.0:
		_kill_lamp(best, 10.0, 20.0)

func _collapse(forced = null) -> void:
	var local = _room_centre_local()
	if forced != null:
		local = forced
	var at = _room_centre_world()
	if world.player != null and world.player.global_transform.origin.distance_to(at) < 9.0:
		return
	var mb = MeshBuilder.new()
	for i in range(9):
		var off = Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.08, 0.7), rng.randf_range(-1.6, 1.6))
		var s = Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.12, 0.3), rng.randf_range(0.3, 0.9))
		var mat = "metal"
		if rng.randf() > 0.4:
			mat = "rust"
		mb.add_box(local + off, s, mat, 1.0, MeshBuilder.ALL_FACES, true)
	var holder = Spatial.new()
	holder.name = "Debris%d" % debris.size()
	facility.root.add_child(holder)
	mb.commit(holder, facility.mats.mats)
	mb.commit_collision(holder)
	debris.append(holder)
	AudioDirector.play_at("clank_2", at, 0.0)
	AudioDirector.play_at("drop", at, -2.0)
