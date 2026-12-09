extends Node
# Diagnostic: what lights exist indoors, what materials the interior meshes carry,
# and a frame of the ship's wall monitor so its orientation can be read by pixels.
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://diag_%s.png" % name))

func _dump_lights(root, tag: String) -> void:
	var n = 0
	var stack = [root]
	while not stack.empty():
		var node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if node is OmniLight:
			n += 1
			print("LIGHT %s omni pos=%s range=%.1f energy=%.2f visible=%s shadow=%s" % [tag, str(node.global_transform.origin), node.omni_range, node.light_energy, str(node.visible), str(node.shadow_enabled)])
		elif node is SpotLight:
			n += 1
			print("LIGHT %s spot pos=%s range=%.1f energy=%.2f visible=%s shadow=%s" % [tag, str(node.global_transform.origin), node.spot_range, node.light_energy, str(node.visible), str(node.shadow_enabled)])
		elif node is DirectionalLight:
			n += 1
			print("LIGHT %s dir energy=%.2f visible=%s" % [tag, node.light_energy, str(node.visible)])
	print("LIGHT %s total=%d" % [tag, n])

func _dump_meshes(root, tag: String) -> void:
	var stack = [root]
	var no_mat = 0
	var meshes = 0
	while not stack.empty():
		var node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if node is MeshInstance:
			meshes += 1
			var mat = node.material_override
			var name = "override"
			if mat == null:
				if node.mesh != null and node.mesh.get_surface_count() > 0:
					mat = node.mesh.surface_get_material(0)
					name = "surface"
				if mat == null:
					no_mat += 1
					name = "NONE"
			var desc = "?"
			if mat is SpatialMaterial:
				desc = "albedo=%s emis=%s e_energy=%.2f unshaded=%s cull=%d" % [str(mat.albedo_color), str(mat.emission_enabled), mat.emission_energy, str(mat.flags_unshaded), mat.params_cull_mode]
			print("MESH %s %s aabb=%s mat=%s %s" % [tag, String(node.name), str(node.get_aabb().size), name, desc])
	print("MESH %s total=%d no_material=%d" % [tag, meshes, no_mat])

func _run():
	yield(_wait(6), "completed")
	GameState.start_new_run(777001)
	yield(_wait(30), "completed")
	_dump_lights(world.ship.root, "ship")
	_dump_meshes(world.ship.root, "ship")
	if world.player != null:
		world.player.teleport(Vector3(-3.0, 1.2, 1.1), Vector3(0, 0, -1))
		if not world.player.flashlight_on:
			world.player.toggle_flashlight()
	yield(_wait(20), "completed")
	_shot("monitor")
	var mode = OS.get_environment("VS_MAT")
	if mode == "unshaded":
		var lib = WorldMaterials.get_library()
		var n = 0
		for k in lib.mats.keys():
			var m = lib.mats[k]
			if m is SpatialMaterial:
				m.flags_unshaded = true
				n += 1
		print("MAT unshaded applied=", n)
		yield(_wait(10), "completed")
		_shot("monitor_unshaded")
	elif mode == "cull":
		var lib2 = WorldMaterials.get_library()
		for k in lib2.mats.keys():
			var m2 = lib2.mats[k]
			if m2 is SpatialMaterial:
				m2.params_cull_mode = SpatialMaterial.CULL_DISABLED
		print("MAT cull disabled everywhere")
		yield(_wait(10), "completed")
		_shot("monitor_cull")
	world.launch(2)
	yield(_wait(50), "completed")
	world.enter_facility(false)
	yield(_wait(40), "completed")
	_dump_lights(world.facility.root, "facility")
	print("FACILITY ambient_env=", str(world._env.ambient_light_energy if world._env != null else -1.0), " bg=", str(world._env.background_color if world._env != null else Color(0,0,0)))
	_dump_meshes(world.facility.root, "facility")
	_shot("facility")
	get_tree().quit(0)
