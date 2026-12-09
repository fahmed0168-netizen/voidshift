extends KinematicBody

const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
# Shared monster brain: perception, A* navigation and a five-state machine.
# Subclasses set the tuning numbers and build their own body.

enum State { IDLE, PATROL, INVESTIGATE, CHASE, SEARCH, ATTACK }

var world = null
var nav = null
var nav_offset = Vector3.ZERO
var active = false

var state = State.IDLE
var state_time = 0.0
var path = []
var path_index = 0
var target_point = Vector3.ZERO
var last_known_player = Vector3.ZERO
var has_last_known = false
var velocity = Vector3.ZERO
var attack_cooldown = 0.0
var think_timer = 0.0
var stun_time = 0.0
# Small parts (eyes, hands) are dropped past this distance: they cost nothing to
# look at from across a room and nothing to skip.
var detail_nodes = []
var lod_distance = 12.0
var _lod_t = 0.0

# tuning (overridden by subclasses)
var move_speed = 2.0
var chase_speed = 3.9
var sight_range = 20.0
var sight_fov = 100.0
var hearing_multiplier = 1.6
var attack_range = 1.7
var attack_damage = 32.0
var attack_windup = 0.45
# Recovery between swings. A species that hits hard enough to kill in two hits
# needs a longer recovery, or it can end a full-health player in under four
# seconds with no chance to run. Checked by the attack table in the test suite.
var attack_cooldown_time = 1.3
var search_seconds = 8.0

# One segment of a body: a box with its own lean, in the skin material.
# Segments are batched into a single mesh per material: a monster used to cost
# 19-25 nodes and draw calls, which is what a software rasteriser feels most.
var _body_mb = null
var _body_committed = false
var _mat_keys = {}

func _mat_key(mat) -> String:
	if mat == null:
		return "monster_skin"
	if _mat_keys.empty():
		var lib = WorldMaterials.get_library()
		if lib != null:
			for k in lib.mats.keys():
				_mat_keys[lib.mats[k]] = k
	var found = _mat_keys.get(mat, "")
	if String(found) == "":
		return "monster_skin"
	return String(found)

func _seg(mat, size: Vector3, pos: Vector3, rot_deg: Vector3) -> MeshInstance:
	if _body_mb == null:
		_body_mb = MeshBuilder.new()
	_body_mb.add_box(pos, size, _mat_key(mat), 1.0, MeshBuilder.ALL_FACES, false, rot_deg)
	return null

var _legs = []
var _anim_t = 0.0
# Per-species animation tuning, overridden in each species' _ready().
var anim_rate := 3.4
var anim_amp := 0.12
var anim_lean := 0.05
var anim_idle := 0.012

# A leg is a hip pivot with its thigh and shin merged into it, so it can swing
# as one piece. Only species that call this pay for the extra node.
func _add_leg(mat, hip: Vector3, boxes: Array) -> void:
	var pivot = Spatial.new()
	pivot.name = "Leg"
	pivot.translation = hip
	add_child(pivot)
	var mb = MeshBuilder.new()
	for b in boxes:
		var centre: Vector3 = b[0]
		mb.add_box(centre - hip, b[1], _mat_key(mat), 1.0, MeshBuilder.ALL_FACES, false, b[2])
	var lib = WorldMaterials.get_library()
	mb.commit(pivot, lib.mats if lib != null else {})
	_legs.append(pivot)

func _animate(delta: float) -> void:
	_anim_t += delta
	if state == State.ATTACK:
		_windup_pose()
		return
	var speed = Vector2(velocity.x, velocity.z).length()
	if _legs.size() > 0:
		var phase = _anim_t * (anim_rate + speed * 1.8)
		var amp = clamp(anim_amp + speed * 0.16, anim_amp, 0.55)
		for i in range(_legs.size()):
			var sgn = 1.0 if i % 2 == 0 else -1.0
			_legs[i].rotation.x = sin(phase) * amp * sgn
	# Lurching idle plus a lean into the direction of travel. The AI only ever
	# writes rotation.y, so these two axes are ours.
	# Eased, so the body does not pop upright the frame the swing ends.
	var target_x: float = -clamp(speed * anim_lean, 0.0, 0.10) + sin(_anim_t * 1.6) * anim_idle
	rotation.x = lerp(rotation.x, target_x, 0.30)
	rotation.z = sin(_anim_t * 0.85) * 0.02
	_animate_extra(delta)

# The swing has to be readable before it lands. Bodies are batched into one mesh
# per material, so the readable movement is the whole silhouette rearing back and
# then snapping forward, plus the front pair of legs leaving the floor. Nothing
# here touches damage or timing.
func _windup_pose() -> void:
	var w: float = clamp(state_time / max(0.01, attack_windup), 0.0, 1.0)
	var rear: float = min(1.0, w / 0.78)
	if w < 0.78:
		rotation.x = 0.46 * rear
		rotation.z = sin(_anim_t * 9.0) * 0.045 * rear
	else:
		rotation.x = 0.46 - 0.78 * ((w - 0.78) / 0.22)
		rotation.z = 0.0
	for i in range(_legs.size()):
		if i < 2:
			_legs[i].rotation.x = -0.85 * rear
		else:
			_legs[i].rotation.x = 0.12 * rear

# Species without legs animate whatever suits their silhouette here.
func _animate_extra(_delta: float) -> void:
	pass

func _commit_body() -> void:
	if _body_mb == null or _body_committed:
		return
	_body_committed = true
	var lib = WorldMaterials.get_library()
	_body_mb.commit(self, lib.mats if lib != null else {})

func setup(world_ref, nav_grid, offset: Vector3) -> void:
	world = world_ref
	nav = nav_grid
	nav_offset = offset
	_detail_pass()
	_commit_body()

func _find_shape(n) -> CollisionShape:
	for c in n.get_children():
		if c is CollisionShape:
			return c
		var deeper = _find_shape(c)
		if deeper != null:
			return deeper
	return null

# Procedural surface detail every monster shares: shoulder plates, a chest
# plate, ribs, a spine ridge, a brow and a jaw, and claws. Proportions come from
# the monster's own collision shape, so each species keeps its build, and the
# parts merge into three material chunks instead of costing a node each.
func _detail_pass() -> void:
	var cs = _find_shape(self)
	if cs == null or cs.shape == null:
		return
	var half_w := 0.35
	var height := 1.8
	if cs.shape is CapsuleShape:
		half_w = cs.shape.radius
		height = cs.shape.height
	elif cs.shape is BoxShape:
		half_w = cs.shape.extents.x
		height = cs.shape.extents.y * 2.0
	var y0: float = cs.translation.y - height * 0.5
	var w: float = half_w * 2.0
	var h: float = height
	var mb = MeshBuilder.new()
	var F = MeshBuilder.ALL_FACES
	for sx in [-1.0, 1.0]:
		mb.add_box(Vector3(sx * w * 0.78, y0 + h * 0.73, 0.0), Vector3(w * 0.42, h * 0.11, w * 0.62), "monster_plate", 1.0, F, false)
	mb.add_box(Vector3(0.0, y0 + h * 0.64, -w * 0.40), Vector3(w * 0.66, h * 0.30, w * 0.18), "monster_plate", 1.0, F, false)
	for i in range(3):
		var yy: float = y0 + h * (0.50 + 0.055 * float(i))
		for sx in [-1.0, 1.0]:
			mb.add_box(Vector3(sx * w * 0.40, yy, -w * 0.14), Vector3(w * 0.16, h * 0.022, w * 0.28), "monster_plate", 1.0, F, false)
	for i in range(4):
		mb.add_box(Vector3(0.0, y0 + h * (0.54 + 0.085 * float(i)), w * 0.28), Vector3(w * 0.09, h * 0.05, w * 0.13), "monster_claw", 1.0, F, false)
	mb.add_box(Vector3(0.0, y0 + h * 0.935, -w * 0.20), Vector3(w * 0.42, h * 0.030, w * 0.15), "monster_claw", 1.0, F, false)
	mb.add_box(Vector3(0.0, y0 + h * 0.855, -w * 0.22), Vector3(w * 0.32, h * 0.038, w * 0.19), "monster_plate", 1.0, F, false)
	for sx in [-1.0, 1.0]:
		for i in range(3):
			mb.add_box(Vector3(sx * w * 0.52 + (float(i) - 1.0) * w * 0.07, y0 + h * 0.40, -w * 0.08), Vector3(w * 0.045, h * 0.085, w * 0.045), "monster_claw", 1.0, F, false)
	var holder = Spatial.new()
	holder.name = "Detail"
	add_child(holder)
	var lib = WorldMaterials.get_library()
	if lib != null:
		mb.commit(holder, lib.mats)

# A shovel or a stun charge puts the monster down for a moment: it forgets where
# you were and stands still until the timer runs out.
func stun(seconds: float) -> void:
	stun_time = max(stun_time, seconds)
	state_time = 0.0
	path = []
	path_index = 0
	has_last_known = false
	velocity = Vector3.ZERO

func hear_noise(pos: Vector3, loudness: float) -> void:
	if not active:
		return
	if state == State.CHASE or state == State.ATTACK:
		return
	var d = global_transform.origin.distance_to(pos)
	if d <= loudness * hearing_multiplier:
		last_known_player = pos
		has_last_known = true
		_set_state(State.INVESTIGATE)
		AudioDirector.play_at("monster_alert", global_transform.origin, -12.0, rand_range(0.85, 1.05), 10.0)

func _set_state(s: int) -> void:
	state = s
	state_time = 0.0
	if s == State.PATROL:
		_pick_patrol_target()
	elif s == State.INVESTIGATE:
		_path_to(last_known_player)
	elif s == State.CHASE:
		_path_to(last_known_player)
	elif s == State.SEARCH:
		_pick_patrol_target()
	elif s == State.ATTACK:
		# The warning has to land before the hit, not on it: this fires once, at
		# the start of the windup, because entering the attack only happens once
		# per swing.
		AudioDirector.play_at("monster_windup", global_transform.origin, -5.0, rand_range(0.92, 1.08), 14.0)

func _pick_patrol_target() -> void:
	if nav == null:
		return
	# Wander toward a random walkable point near the current position.
	var base = global_transform.origin - nav_offset
	var best = base
	for i in range(8):
		var probe = base + Vector3(rand_range(-18, 18), 0, rand_range(-18, 18))
		if nav.is_walkable_world(_level_of(base), probe):
			best = probe
			break
	target_point = best
	_path_to(best)

func _level_of(pos: Vector3) -> int:
	if pos.y < -2.0:
		return -1
	return 0

func _path_to(world_target: Vector3) -> void:
	if nav == null:
		return
	var from = global_transform.origin - nav_offset
	var to = world_target - nav_offset
	var raw: Array = nav.find_path(from, to)
	path = []
	path_index = 0
	for p in raw:
		path.append(Vector3(p.x, p.y, p.z) + nav_offset)
	if path.size() > 1:
		path_index = 1

func _physics_process(delta):
	_commit_body()
	_animate(delta)
	if not active or world == null or world.player == null:
		velocity = Vector3.ZERO
		return
	_update_lod(delta)
	if stun_time > 0.0:
		stun_time = max(0.0, stun_time - delta)
		velocity = Vector3.ZERO
		return
	attack_cooldown = max(0.0, attack_cooldown - delta)
	state_time += delta
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = Consts.AI_TICK_INTERVAL
		_think(delta)
	_move(delta)

func _update_lod(delta: float) -> void:
	_lod_t += delta
	if _lod_t < 0.25 or world == null or world.player == null:
		return
	_lod_t = 0.0
	var far: bool = global_transform.origin.distance_to(world.player.global_transform.origin) > lod_distance
	for n in detail_nodes:
		if is_instance_valid(n):
			n.visible = not far

func _think(_delta) -> void:
	var player = world.player
	if player == null or player.dead:
		if state != State.PATROL:
			_set_state(State.PATROL)
		return
	var to_player: Vector3 = player.global_transform.origin - global_transform.origin
	var dist = to_player.length()
	var sees = _can_see_player(player, dist, to_player)
	if sees:
		last_known_player = player.global_transform.origin
		has_last_known = true
		if dist <= attack_range and attack_cooldown <= 0.0:
			# Only enter the attack once. Re-entering every think tick (10x a
			# second) reset state_time and the windup never elapsed, so a
			# monster standing on top of the player never dealt damage.
			if state != State.ATTACK:
				_set_state(State.ATTACK)
			return
		if state != State.CHASE:
			_set_state(State.CHASE)
			AudioDirector.play_at("monster_scream", global_transform.origin, -8.0, rand_range(0.9, 1.1), 18.0)
		_path_to(last_known_player)
		return
	match state:
		State.CHASE:
			# Lost sight: go to the last place we saw them and search there.
			_set_state(State.SEARCH)
		State.SEARCH:
			if state_time > search_seconds:
				_set_state(State.PATROL)
		State.INVESTIGATE:
			if state_time > 12.0:
				_set_state(State.PATROL)
		State.ATTACK:
			if state_time > 0.6:
				_set_state(State.CHASE)
		State.IDLE:
			if state_time > 1.0:
				_set_state(State.PATROL)

func _can_see_player(player, dist: float, to_player: Vector3) -> bool:
	if dist > sight_range:
		return false
	var forward = -global_transform.basis.z
	var flat = Vector3(to_player.x, 0, to_player.z).normalized()
	if rad2deg(acos(clamp(forward.dot(flat), -1.0, 1.0))) > sight_fov * 0.5:
		return false
	var space = get_world().direct_space_state
	var from = global_transform.origin + Vector3(0, 1.4, 0)
	var to = player.global_transform.origin + Vector3(0, 1.2, 0)
	var hit = space.intersect_ray(from, to, [self, player], 1)
	return hit.empty()

func _move(delta) -> void:
	if state == State.ATTACK:
		velocity = Vector3.ZERO
		if state_time >= attack_windup and attack_cooldown <= 0.0:
			attack_cooldown = attack_cooldown_time
			var player = world.player
			if player != null and not player.dead:
				if player.global_transform.origin.distance_to(global_transform.origin) <= attack_range + 0.6:
					player.take_damage(attack_damage, global_transform.origin)
					AudioDirector.play_at("monster_growl_1", global_transform.origin, -4.0, 1.1, 12.0)
		return
	var target: Vector3 = Vector3.ZERO
	var speed = move_speed
	if path_index < path.size():
		target = path[path_index]
		var flat = Vector3(target.x - global_transform.origin.x, 0, target.z - global_transform.origin.z)
		if flat.length() < 0.6:
			path_index += 1
			if path_index >= path.size():
				path = []
				path_index = 0
			return
		if state == State.CHASE:
			speed = chase_speed
		elif state == State.INVESTIGATE:
			speed = move_speed * 1.25
		var dir = flat.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		velocity.y -= Consts.GRAVITY * delta
		# Face the direction of travel.
		var look = global_transform.origin + dir
		if abs(dir.x) + abs(dir.z) > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clamp(delta * 6.0, 0.0, 1.0))
	else:
		velocity.x = lerp(velocity.x, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		velocity.z = lerp(velocity.z, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		velocity.y -= Consts.GRAVITY * delta
		if state == State.PATROL and state_time > 2.0:
			_set_state(State.PATROL)
	velocity = move_and_slide(velocity, Vector3.UP, true, 4, deg2rad(50.0))
	if state == State.CHASE and randf() < delta * 0.8:
		AudioDirector.play_at("monster_step_%d" % (randi() % 2 + 1), global_transform.origin, -10.0, rand_range(0.85, 1.05), 14.0)

func add_presence_loop() -> void:
	# A looping rasp on the monster itself, so its approach is audible before it
	# is visible. Distance does the work: no timer, no sting, nothing on a clock.
	if has_node("Presence"):
		return
	# Each species gets its own presence loop where one exists.
	var species = get_script().resource_path.get_file().get_basename().to_lower()
	var stream = AudioDirector.stream_for("presence_" + species)
	if stream == null:
		stream = AudioDirector.stream_for("monster_presence")
	if stream == null:
		return
	var p = AudioStreamPlayer3D.new()
	p.name = "Presence"
	p.bus = "SFX"
	p.stream = stream
	p.unit_db = -16.0
	p.unit_size = 7.0
	p.max_distance = 34.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.pitch_scale = rand_range(0.86, 1.12)
	add_child(p)
	p.play()
