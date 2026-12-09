extends KinematicBody
# First-person crew member: movement, stamina, carry weight, flashlight,
# interaction and damage. One script, but every system it drives lives in its
# own helper so it stays readable.

signal died
signal health_changed(hp, max_hp)
signal stamina_changed(value)
signal battery_changed(value)
signal prompt_changed(text)
signal held_changed(item)
signal noise_made(position, loudness)

const CAPSULE_RADIUS := Consts.PLAYER_RADIUS
const LOCKPICK_SECONDS := 2.5
const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.05

var velocity = Vector3.ZERO
var head: Spatial
var camera: Camera
var flashlight: SpotLight
var spill: SpotLight
var hand: Spatial
var collider: CollisionShape

var health = Consts.MAX_HEALTH
var stamina = Consts.MAX_STAMINA
var battery = Consts.FLASHLIGHT_MAX_BATTERY
var flashlight_on = false
var crouching = false
var sprinting = false
var dead = false
var held_item = null
var world = null
var attack_cooldown = 0.0
var lockpick_progress := 0.0
var lockpick_target = null
var lockpick_override := false
var surface_type = "concrete"
var spawn_transform = Transform()

var _stamina_delay = 0.0
var _step_distance = 0.0
var _bob_phase = 0.0
var _bob_amount = 0.0
var _shake = 0.0
var _invuln = 0.0
var _heart_t = 0.0
var _focus = null
var _probe_timer = 0.0
var _low_battery_warned = false
var _mouse_captured = true
var _flash_time = 0.0

func _ready():
	collision_layer = 2
	collision_mask = 1 | 4
	spawn_transform = global_transform
	_build_body()
	_build_camera()
	_build_flashlight()
	emit_signal("health_changed", health, Consts.MAX_HEALTH)
	emit_signal("stamina_changed", stamina)
	emit_signal("battery_changed", battery)

func _fit_capsule(total_height: float) -> void:
	# A box collider: predictable on the 38 degree stair ramps and it keeps the
	# eye exactly where the camera expects to be.
	var box: BoxShape = collider.shape
	box.extents = Vector3(Consts.PLAYER_RADIUS, total_height * 0.5, Consts.PLAYER_RADIUS)
	collider.translation = Vector3(0, total_height * 0.5, 0)
	head.translation.y = total_height - 0.15

func _build_body() -> void:
	collider = CollisionShape.new()
	var box := BoxShape.new()
	box.extents = Vector3(Consts.PLAYER_RADIUS, STAND_HEIGHT * 0.5, Consts.PLAYER_RADIUS)
	collider.shape = box
	collider.translation = Vector3(0, STAND_HEIGHT * 0.5, 0)
	add_child(collider)

func _build_camera() -> void:
	head = Spatial.new()
	head.name = "Head"
	head.translation = Vector3(0, STAND_HEIGHT - 0.15, 0)
	add_child(head)
	camera = Camera.new()
	camera.fov = Settings.fov
	camera.near = 0.05
	camera.far = 120.0
	camera.current = true
	head.add_child(camera)
	hand = Spatial.new()
	hand.name = "Hand"
	hand.translation = Vector3(0.32, -0.28, -0.62)
	camera.add_child(hand)

func _build_flashlight() -> void:
	flashlight = SpotLight.new()
	flashlight.name = "Flashlight"
	var lens = 1.3 if GameState.equipment_count("lens") > 0 else 1.0
	flashlight.spot_range = Consts.FLASHLIGHT_RANGE * lens
	flashlight.spot_angle = Consts.FLASHLIGHT_ANGLE
	# A flat disc with a defined edge reads as a beam; the old 2.2 made a soft
	# radial blob with no cone boundary.
	flashlight.spot_angle_attenuation = 0.75
	flashlight.spot_attenuation = 1.15
	flashlight.light_energy = 2.6
	flashlight.light_color = Color(1.0, 0.96, 0.86)
	flashlight.light_specular = 0.25
	flashlight.shadow_enabled = Settings.shadow_enabled()
	flashlight.translation = Vector3(0.12, -0.08, -0.1)
	flashlight.visible = false
	camera.add_child(flashlight)
	# Dimmer, wider spill outside the cone, so the edge is visible against it.
	# No shadows: this light exists to shape the falloff, not to cast.
	spill = SpotLight.new()
	spill.name = "FlashlightSpill"
	spill.spot_range = Consts.FLASHLIGHT_RANGE * lens * 0.85
	spill.spot_angle = Consts.FLASHLIGHT_ANGLE * 1.9
	spill.spot_angle_attenuation = 2.8
	spill.spot_attenuation = 1.6
	spill.light_energy = 0.0
	spill.light_color = Color(1.0, 0.96, 0.86)
	spill.light_specular = 0.0
	spill.shadow_enabled = false
	spill.translation = Vector3(0.12, -0.08, -0.1)
	spill.visible = false
	camera.add_child(spill)

func _input(event):
	if dead:
		return
	if event is InputEventMouseMotion and _mouse_captured:
		var sens: float = Settings.mouse_sensitivity * 0.012
		rotate_y(-event.relative.x * sens)
		var pitch_delta = -event.relative.y * sens
		if Settings.invert_y:
			pitch_delta = -pitch_delta
		head.rotation.x = clamp(head.rotation.x + pitch_delta, -1.45, 1.45)

func _unhandled_input(event):
	if dead:
		return
	if event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("drop"):
		drop_held()
	elif event.is_action_pressed("interact"):
		do_interact()
	elif event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT:
		try_attack()
	elif event.is_action_pressed("jump") and is_on_floor() and not crouching:
		velocity.y = Consts.JUMP_VELOCITY
		AudioDirector.play_at("step_%s_%d" % [surface_type, randi() % 3 + 1], global_transform.origin, -12.0, 0.9)

func _physics_process(delta):
	if dead:
		return
	attack_cooldown = max(0.0, attack_cooldown - delta)
	_handle_lockpick(delta)
	_handle_move(delta)
	_handle_flashlight(delta)
	_handle_probe(delta)
	_handle_bob(delta)

func _handle_move(delta):
	var input_vec = Vector3.ZERO
	if Input.is_action_pressed("move_forward"):
		input_vec.z -= 1
	if Input.is_action_pressed("move_back"):
		input_vec.z += 1
	if Input.is_action_pressed("move_left"):
		input_vec.x -= 1
	if Input.is_action_pressed("move_right"):
		input_vec.x += 1
	input_vec = input_vec.normalized()
	var world_dir = transform.basis.xform(input_vec)
	world_dir.y = 0

	var want_crouch = Input.is_action_pressed("crouch")
	if want_crouch != crouching:
		crouching = want_crouch
		var target_h = CROUCH_HEIGHT if crouching else STAND_HEIGHT
		_fit_capsule(target_h)
		head.translation.y = target_h - 0.15
		if not crouching:
			# Refuse to stand up inside geometry.
			var space = get_world().direct_space_state
			var from = global_transform.origin + Vector3(0, 0.2, 0)
			var to = global_transform.origin + Vector3(0, STAND_HEIGHT + 0.2, 0)
			var hit = space.intersect_ray(from, to, [self], 1)
			if not hit.empty():
				crouching = true
				_fit_capsule(CROUCH_HEIGHT)

	var carry_weight = 0.0
	var carry_two_handed = false
	if held_item != null and is_instance_valid(held_item):
		carry_weight = float(held_item.mass_kg)
		carry_two_handed = bool(held_item.two_handed)
	var weight_factor: float = clamp(1.0 - (carry_weight * Consts.CARRY_PENALTY_PER_KG), 0.45, 1.0)
	if GameState.equipment_count("armor") > 0:
		weight_factor *= 0.92

	var speed = Consts.WALK_SPEED
	sprinting = false
	var want_sprint = Input.is_action_pressed("sprint") and not crouching and not carry_two_handed and input_vec.length() > 0.1
	if want_sprint and stamina > 1.0:
		speed = Consts.SPRINT_SPEED
		sprinting = true
		stamina = max(0.0, stamina - Consts.STAMINA_DRAIN * delta)
		_stamina_delay = Consts.STAMINA_RECOVER_DELAY
		emit_signal("stamina_changed", stamina)
	elif crouching:
		speed = Consts.CROUCH_SPEED
	else:
		if _stamina_delay > 0.0:
			_stamina_delay -= delta
		else:
			var before = stamina
			stamina = min(Consts.MAX_STAMINA, stamina + Consts.STAMINA_REGEN * delta)
			if int(before) != int(stamina):
				emit_signal("stamina_changed", stamina)
	speed *= weight_factor

	var target = world_dir * speed
	var accel = Consts.ACCEL_GROUND if is_on_floor() else Consts.ACCEL_AIR
	velocity.x = lerp(velocity.x, target.x, clamp(accel * delta, 0.0, 1.0))
	velocity.z = lerp(velocity.z, target.z, clamp(accel * delta, 0.0, 1.0))
	velocity.y -= Consts.GRAVITY * delta
	velocity = move_and_slide(velocity, Vector3.UP, true, 4, deg2rad(46.0))

	var horiz = Vector2(velocity.x, velocity.z).length()
	if horiz > 0.6 and is_on_floor():
		_step_distance += horiz * delta
		var stride = 2.3 if sprinting else (1.9 if not crouching else 1.4)
		if _step_distance >= stride:
			_step_distance = 0.0
			var key = "step_%s_%d" % [surface_type, randi() % 3 + 1]
			AudioDirector.play_at(key, global_transform.origin, -14.0 + (3.0 if sprinting else 0.0), rand_range(0.92, 1.08))
			var loud = 9.0 if sprinting else (4.5 if not crouching else 1.8)
			emit_signal("noise_made", global_transform.origin, loud)

func _handle_flashlight(delta):
	if flashlight_on:
		battery = max(0.0, battery - Consts.FLASHLIGHT_DRAIN * delta)
		emit_signal("battery_changed", battery)
		if battery <= 0.0:
			set_flashlight(false)
			AudioDirector.play_at("flashlight_click", global_transform.origin, -8.0, 0.85)
		elif battery < 20.0:
			_flash_time += delta
			flashlight.light_energy = 1.4 + 0.9 * abs(sin(_flash_time * 6.0)) if fmod(_flash_time, 3.0) < 1.2 else 2.1
			_sync_spill()
			if not _low_battery_warned:
				_low_battery_warned = true
				AudioDirector.play("beep", -14.0, 0.6)
		else:
			flashlight.light_energy = 1.2
			_sync_spill()

func _sync_spill() -> void:
	if spill != null:
		spill.light_energy = flashlight.light_energy * 0.32

func set_flashlight(on: bool) -> void:
	if on and battery <= 0.0:
		AudioDirector.play_at("flashlight_click", global_transform.origin, -8.0, 0.85)
		return
	flashlight_on = on
	flashlight.visible = on
	if spill != null:
		spill.visible = on
		_sync_spill()
	AudioDirector.play_at("flashlight_click", global_transform.origin, -6.0, rand_range(0.96, 1.04))

func toggle_flashlight() -> void:
	set_flashlight(not flashlight_on)

func recharge_battery(amount: float) -> void:
	battery = clamp(battery + amount, 0.0, Consts.FLASHLIGHT_MAX_BATTERY)
	_low_battery_warned = false
	emit_signal("battery_changed", battery)
	# The same charger tops a stun device back up to its two charges.
	var charges = GameState.equipment_count("stun")
	if charges >= 1 and charges < 2:
		GameState.add_equipment("stun", 1)

func _handle_probe(delta):
	_probe_timer -= delta
	if _probe_timer > 0.0:
		return
	_probe_timer = 0.1
	var space = get_world().direct_space_state
	var from = camera.global_transform.origin
	var to = from - camera.global_transform.basis.z * Consts.INTERACT_RANGE
	var hit = space.intersect_ray(from, to, [self], 1 | 16)
	var found = null
	if not hit.empty():
		var collider_obj = hit.get("collider")
		if collider_obj != null and collider_obj.has_meta("owner_node"):
			found = collider_obj.get_meta("owner_node")
	if found != _focus:
		_focus = found
		if _focus != null and _focus.has_method("get_prompt"):
			emit_signal("prompt_changed", String(_focus.get_prompt()))
		else:
			emit_signal("prompt_changed", "")

func do_interact() -> void:
	# A locked door with a lockpicker in the pack is a hold, not a tap.
	if _focus != null and is_instance_valid(_focus) and _focus.has_method("unlock") and bool(_focus.locked) and GameState.equipment_count("lockpick") > 0:
		return
	if _focus != null and is_instance_valid(_focus) and _focus.has_method("interact"):
		_focus.interact(self)
		# Refresh the prompt immediately so the HUD does not lag a frame.
		if _focus != null and is_instance_valid(_focus) and _focus.has_method("get_prompt"):
			emit_signal("prompt_changed", String(_focus.get_prompt()))

func pick_up(item) -> void:
	if dead:
		return
	if held_item != null:
		AudioDirector.play_at("error_beep", global_transform.origin, -10.0)
		return
	held_item = item
	var target = Transform()
	# Low and off to the right, angled away from the centre line: the carried
	# item must never cover the floor you are walking on or the corridor ahead.
	var offset = Vector3(0.40, -0.50, -0.80)
	if item.two_handed:
		offset = Vector3(0.34, -0.56, -0.88)
	target.origin = camera.global_transform.origin + camera.global_transform.basis.xform(offset)
	target.basis = camera.global_transform.basis * Basis(Vector3(0, 1, 0), deg2rad(-22.0)) * Basis(Vector3(0, 0, 1), deg2rad(16.0))
	item.hold(self, target)
	AudioDirector.play_at("pickup", global_transform.origin, -6.0, rand_range(0.95, 1.05))
	emit_signal("held_changed", item)
	emit_signal("prompt_changed", "")

func drop_held() -> void:
	if held_item == null or not is_instance_valid(held_item):
		held_item = null
		return
	var item = held_item
	held_item = null
	var dir = -camera.global_transform.basis.z
	item.global_transform.origin = camera.global_transform.origin + dir * 0.9
	item.drop(dir * Consts.DROP_IMPULSE * clamp(item.mass_kg * 0.4, 0.6, 4.0))
	AudioDirector.play_at("drop", global_transform.origin, -6.0, rand_range(0.9, 1.1))
	emit_signal("held_changed", null)

# Hold E on a locked door with a lockpicker: 2.5 s of progress, then it opens.
func _handle_lockpick(delta: float) -> void:
	var d = _focus
	var can_pick = d != null and is_instance_valid(d) and d.has_method("unlock") and bool(d.locked) and GameState.equipment_count("lockpick") > 0
	var holding = lockpick_override or Input.is_action_pressed("interact")
	if not can_pick or not holding or dead:
		lockpick_progress = 0.0
		lockpick_target = null
		return
	if lockpick_target != d:
		lockpick_target = d
		lockpick_progress = 0.0
	lockpick_progress += delta
	emit_signal("prompt_changed", "Picking lock  %d%%" % int(min(100.0, lockpick_progress / LOCKPICK_SECONDS * 100.0)))
	if lockpick_progress >= LOCKPICK_SECONDS:
		d.unlock()
		lockpick_progress = 0.0
		lockpick_target = null
		AudioDirector.play_at("clank_2", global_transform.origin, -5.0)
		emit_signal("prompt_changed", String(d.get_prompt()))

# Left click. A shovel is a short, loud swing that stuns whatever is in front of
# you; a stun device drops every monster around you but has limited charges.
func try_attack() -> void:
	if dead or attack_cooldown > 0.0 or world == null:
		return
	if GameState.equipment_count("shovel") > 0:
		attack_cooldown = 0.8
		stamina = max(0.0, stamina - 18.0)
		emit_signal("stamina_changed", stamina)
		emit_signal("noise_made", global_transform.origin, 1.4)
		AudioDirector.play_at("clank_1", global_transform.origin, -6.0, 0.85)
		_strike(2.4, 2.5, 4.0)
	elif GameState.equipment_count("stun") > 0:
		if not GameState.use_equipment("stun"):
			return
		attack_cooldown = 1.2
		AudioDirector.play_at("beep", global_transform.origin, -4.0, 0.7)
		emit_signal("noise_made", global_transform.origin, 0.6)
		_strike(6.0, 4.0, 0.0)

func _strike(reach: float, stun_seconds: float, knockback: float) -> void:
	var fwd = -camera.global_transform.basis.z
	for m in world.monsters:
		if not is_instance_valid(m):
			continue
		var to = m.global_transform.origin - global_transform.origin
		if to.length() > reach:
			continue
		if knockback > 0.0 and fwd.dot(to.normalized()) < 0.35:
			continue
		m.stun(stun_seconds)
		if knockback > 0.0:
			m.velocity = to.normalized() * knockback

func take_damage(amount: float, from_position: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	# A short window after a hit, so two monsters on top of you do not delete
	# the whole health bar in the same frame.
	if _invuln > 0.0:
		return
	_invuln = 0.5
	# Protective gear soaks a third of every hit.
	if GameState.equipment_count("armor") > 0:
		amount *= 0.65
	health = max(0.0, health - amount)
	emit_signal("health_changed", health, Consts.MAX_HEALTH)
	_shake = 0.6
	AudioDirector.play_at("hurt_%d" % (randi() % 2 + 1), global_transform.origin, -3.0)
	if health <= 0.0:
		_die()

func heal(amount: float) -> void:
	if dead:
		return
	health = min(Consts.MAX_HEALTH, health + amount)
	emit_signal("health_changed", health, Consts.MAX_HEALTH)

func _die() -> void:
	dead = true
	drop_held()
	emit_signal("died")
	AudioDirector.play("alarm", -6.0, 0.9)

func _handle_bob(delta):
	_invuln = max(0.0, _invuln - delta)
	if not dead and health <= 35.0:
		_heart_t -= delta
		if _heart_t <= 0.0:
			_heart_t = 1.15
			AudioDirector.play("heartbeat", -11.0, 1.0)
	if not Settings.head_bob:
		head.translation.y = lerp(head.translation.y, (CROUCH_HEIGHT if crouching else STAND_HEIGHT) - 0.15, 0.2)
		return
	var horiz = Vector2(velocity.x, velocity.z).length()
	_bob_amount = lerp(_bob_amount, clamp(horiz / Consts.SPRINT_SPEED, 0.0, 1.0), clamp(delta * 6.0, 0.0, 1.0))
	_bob_phase += delta * (6.0 + horiz * 1.2)
	var base_y = (CROUCH_HEIGHT if crouching else STAND_HEIGHT) - 0.15
	var bob = sin(_bob_phase) * 0.035 * _bob_amount
	var sway = cos(_bob_phase * 0.5) * 0.02 * _bob_amount
	head.translation.y = base_y + bob
	head.translation.x = sway
	if _shake > 0.0:
		_shake = max(0.0, _shake - delta * 2.0)
		head.translation.x += rand_range(-1, 1) * _shake * 0.05
		head.translation.y += rand_range(-1, 1) * _shake * 0.05

func teleport(pos: Vector3, face_dir: Vector3 = Vector3.ZERO) -> void:
	global_transform.origin = pos + Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO
	if face_dir.length() > 0.01:
		var flat = Vector3(face_dir.x, 0, face_dir.z).normalized()
		look_at(global_transform.origin + flat, Vector3.UP)
		head.rotation.x = 0.0

func set_mouse_captured(value: bool) -> void:
	_mouse_captured = value
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE)

func carried_weight() -> float:
	if held_item != null and is_instance_valid(held_item):
		return float(held_item.mass_kg)
	return 0.0
