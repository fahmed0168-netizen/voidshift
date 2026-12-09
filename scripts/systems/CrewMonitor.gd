extends Reference
# Wall monitor in the ship: a live viewport showing crew positions and the
# distance to the facility entrance.

var viewport: Viewport
var canvas: Control
var world = null
var ship = null

func build(world_node, ship_builder) -> void:
	world = world_node
	ship = ship_builder
	if ship == null or ship.monitor_screen == null:
		return
	viewport = Viewport.new()
	viewport.size = Vector2(256, 144)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = Viewport.UPDATE_ALWAYS
	viewport.usage = Viewport.USAGE_2D
	canvas = Control.new()
	canvas.set_script(load("res://scripts/systems/CrewMap.gd"))
	canvas.rect_min_size = Vector2(256, 144)
	canvas.world_ref = world
	viewport.add_child(canvas)
	world_node.add_child(viewport)
	var mat: SpatialMaterial = ship.monitor_screen.material_override.duplicate()
	mat.albedo_texture = viewport.get_texture()
	mat.emission_enabled = true
	mat.emission = Color(1, 1, 1)
	mat.emission_energy = 1.0
	mat.flags_unshaded = true
	# A viewport texture arrives upside down on a mesh quad, so the wall monitor
	# read as a mirror image. Flip the UVs rather than the viewport.
	mat.uv1_scale = Vector3(1.0, -1.0, 1.0)
	mat.uv1_offset = Vector3(0.0, 1.0, 0.0)
	ship.monitor_screen.material_override = mat
	# The second wall monitor was a flat cyan slab. Same live crew map, its own
	# material instance so the UV flip can be tuned per quad.
	if ship.monitor_screen2 != null:
		var mat2: SpatialMaterial = mat.duplicate()
		ship.monitor_screen2.material_override = mat2
