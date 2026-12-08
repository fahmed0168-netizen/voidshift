extends RigidBody
# A piece of scrap: physics body with a value, a weight and a carry class.

var entry: Dictionary = {}
var scrap_id = ""
var display_name = "scrap"
var value = 0
var mass_kg = 1.0
var two_handed = false
var held = false
var deposited = false
var holder = null
var _hold_target = Transform()
var _orig_mats = {}
var net_id = -1
var world_ref = null

func setup(type_entry: Dictionary, rolled_value: int) -> void:
	entry = type_entry
	scrap_id = String(type_entry["id"])
	display_name = String(type_entry["name"])
	value = rolled_value
	mass_kg = float(type_entry["weight"])
	two_handed = bool(type_entry["two_handed"])
	mass = clamp(mass_kg, 0.5, 40.0)
	gravity_scale = 1.0
	contact_monitor = false
	can_sleep = true
	continuous_cd = false
	angular_damp = 0.6
	linear_damp = 0.15
	friction = 0.9
	bounce = 0.08
	collision_layer = 4
	collision_mask = 1 | 4
	_add_visual(type_entry)
	_add_collision(type_entry)

func _add_visual(type_entry: Dictionary) -> void:
	var mi = MeshInstance.new()
	var size: Vector3 = type_entry["size"]
	if String(type_entry["shape"]) == "cylinder":
		var cyl = CylinderMesh.new()
		cyl.top_radius = size.x
		cyl.bottom_radius = size.x
		cyl.height = size.y
		cyl.radial_segments = 10
		cyl.rings = 1
		mi.mesh = cyl
	else:
		var box = CubeMesh.new()
		box.size = size
		mi.mesh = box
	mi.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_ON
	var mat_name = String(type_entry["mat"])
	var lib = WorldMaterials.get_library()
	if lib != null and lib.mats.has(mat_name):
		mi.material_override = lib.mats[mat_name]
	add_child(mi)
	if scrap_id == "shard":
		var glow = OmniLight.new()
		glow.light_color = Color(0.45, 0.9, 0.85)
		glow.light_energy = 0.6
		glow.omni_range = 3.0
		glow.shadow_enabled = false
		add_child(glow)

func _add_collision(type_entry: Dictionary) -> void:
	var cs = CollisionShape.new()
	var size: Vector3 = type_entry["size"]
	var shape = BoxShape.new()
	if String(type_entry["shape"]) == "cylinder":
		shape.extents = Vector3(size.x, size.y * 0.5, size.x)
	else:
		shape.extents = size * 0.5
	cs.shape = shape
	add_child(cs)
	var body = StaticBody.new()
	body.name = "InteractProxy"
	body.collision_layer = 16
	body.collision_mask = 0
	var proxy_shape = CollisionShape.new()
	var proxy_box = BoxShape.new()
	proxy_box.extents = Vector3(max(size.x, 0.35), max(size.y, 0.35), max(size.z, 0.35))
	proxy_shape.shape = proxy_box
	body.add_child(proxy_shape)
	body.set_meta("owner_node", self)
	add_child(body)

func get_prompt() -> String:
	if deposited:
		return ""
	return "Pick up %s (%d cr, %.1f kg)" % [display_name, value, mass_kg]

func interact(player) -> void:
	if deposited or held:
		return
	player.pick_up(self)
	# Tell the crew this one is gone, so nobody else picks up a ghost.
	if world_ref != null:
		world_ref.on_scrap_taken(self)

func hold(player, target: Transform) -> void:
	held = true
	holder = player
	mode = RigidBody.MODE_KINEMATIC
	sleeping = false
	# Held view model only: normalize by the item's own size, so a two-metre rod
	# and a circuit board both sit small in the hands instead of filling the
	# screen. Full size comes back the moment it is dropped.
	var longest = 0.0
	for c in get_children():
		if c is MeshInstance and c.mesh != null:
			var a = c.mesh.get_aabb()
			longest = max(longest, max(a.size.x, max(a.size.y, a.size.z)))
	var s = 1.0
	if longest > 0.001:
		s = clamp(0.18 / longest, 0.05, 1.0)
	# The scale goes into the hold target's basis: _physics_process assigns the
	# node's transform from the target every frame, which would wipe a node
	# scale straight back off again.
	_hold_target = Transform(target.basis.scaled(Vector3(s, s, s)), target.origin)
	# A lighter held material so the thing in your hands reads as an object
	# rather than a black slab against the dark corridor.
	_orig_mats = {}
	for c in get_children():
		if c is MeshInstance and c.material_override is SpatialMaterial:
			var lit = (c.material_override as SpatialMaterial).duplicate()
			lit.albedo_color = lit.albedo_color.lightened(0.42)
			lit.roughness = min(0.85, lit.roughness + 0.15)
			_orig_mats[c] = c.material_override
			c.material_override = lit

func release() -> void:
	held = false
	holder = null
	scale = Vector3(1, 1, 1)
	for c in _orig_mats.keys():
		if is_instance_valid(c):
			c.material_override = _orig_mats[c]
	_orig_mats = {}
	mode = RigidBody.MODE_RIGID
	sleeping = false

func drop(impulse: Vector3) -> void:
	release()
	apply_central_impulse(impulse)

func as_dict() -> Dictionary:
	return {"id": scrap_id, "name": display_name, "value": value, "weight": mass_kg}

func _physics_process(delta):
	if held:
		var t = global_transform
		t.origin = t.origin.linear_interpolate(_hold_target.origin, clamp(delta * 16.0, 0.0, 1.0))
		t.basis = _hold_target.basis
		global_transform = t
