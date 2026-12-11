extends Node
# One frame from the same place in each build, for bisecting the interior that
# renders black. Ship, surface and facility, same seed, same pose, same settings.
var world = null
var tag = "run"

func _ready():
	tag = OS.get_environment("VS_TAG")
	if tag == "":
		tag = "run"
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _wait(n):
	for i in range(n):
		yield(get_tree(), "idle_frame")

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT ", name, " ", img.save_png("user://bis_%s_%s.png" % [tag, name]))

func _flash() -> void:
	if world.player != null and world.player.has_method("toggle_flashlight") and not world.player.flashlight_on:
		world.player.toggle_flashlight()

func _run():
	yield(_wait(4), "completed")
	GameState.start_new_run(777001)
	yield(_wait(30), "completed")
	_flash()
	yield(_wait(20), "completed")
	_shot("ship")
	world.launch(2)
	yield(_wait(60), "completed")
	_flash()
	yield(_wait(20), "completed")
	_shot("surface")
	world.enter_facility(false)
	yield(_wait(60), "completed")
	# Diagnostic switches for the floor-seam hunt. Each one isolates one layer.
	var near_env = OS.get_environment("VS_NEAR")
	if near_env != "":
		world.player.camera.near = float(near_env)
		world.player.camera.far = 120.0
		print("SEAM near=", world.player.camera.near)
	if OS.get_environment("VS_NOLIGHT") != "":
		var stack = [world.facility.root]
		var off = 0
		while not stack.empty():
			var n = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is OmniLight:
				n.visible = false
				off += 1
		print("SEAM lights_off=", off)
	if OS.get_environment("VS_FLAT") != "":
		# keep each material's albedo/texture, drop only the lighting
		var flat_keep = true
		var st2 = [world.facility.root]
		var cnt = 0
		while not st2.empty():
			var n2 = st2.pop_back()
			for c in n2.get_children():
				st2.append(c)
			if n2 is MeshInstance and n2.material_override is SpatialMaterial:
				var fm = (n2.material_override as SpatialMaterial).duplicate()
				fm.flags_unshaded = true
				n2.material_override = fm
				cnt += 1
		print("SEAM flat_meshes=", cnt)
	if OS.get_environment("VS_NOSUN") != "":
		var sun = world.get("_sun")
		if sun != null:
			sun.visible = false
			print("SEAM sun_off")
	if OS.get_environment("VS_NOSHADOW") != "":
		var st5 = [world]
		var c5 = 0
		while not st5.empty():
			var n5 = st5.pop_back()
			for ch5 in n5.get_children():
				st5.append(ch5)
			if n5 is Light:
				if n5.shadow_enabled:
					c5 += 1
				n5.shadow_enabled = false
			if n5 is MeshInstance:
				n5.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF
		print("SEAM shadows_off lights=", c5)
	if OS.get_environment("VS_PERPIXEL") != "":
		var st4 = [world.facility.root]
		var c4 = 0
		while not st4.empty():
			var n4 = st4.pop_back()
			for ch4 in n4.get_children():
				st4.append(ch4)
			if n4 is MeshInstance and n4.material_override is SpatialMaterial:
				var pm = (n4.material_override as SpatialMaterial).duplicate()
				pm.flags_vertex_lighting = false
				n4.material_override = pm
				c4 += 1
		print("SEAM per_pixel_materials=", c4)
	if OS.get_environment("VS_NODEPTH") != "":
		var st3 = [world.facility.root]
		var c3 = 0
		while not st3.empty():
			var n3 = st3.pop_back()
			for ch in n3.get_children():
				st3.append(ch)
			if n3 is MeshInstance and n3.material_override is SpatialMaterial:
				var m = (n3.material_override as SpatialMaterial).duplicate()
				m.params_depth_draw_mode = SpatialMaterial.DEPTH_DRAW_DISABLED
				n3.material_override = m
				c3 += 1
		print("SEAM depth_draw_off=", c3)
	yield(_wait(10), "completed")
	_shot("facility")
	if OS.get_environment("VS_CULLER") == "off" and world.culler != null:
		world.culler.enabled = false
		for entry in world.culler.chunks:
			if is_instance_valid(entry["node"]):
				entry["node"].visible = true
		print("CULLER off, chunks=", world.culler.chunks.size())
		yield(_wait(10), "completed")
		_shot("facility_nocull")
	print("CANVAS ", str(get_viewport().get_texture().get_size()), " rs=", Settings.render_scale())
	get_tree().quit(0)
