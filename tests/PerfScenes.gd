extends Node
# Per-scene frame cost probe. Samples the three places the game actually draws:
# inside the ship, on the moon surface, and inside the facility. For each one it
# reports frame time, script/physics time, draw calls, objects, vertices, and
# the number of lights and shadow-casting lights in the tree.
#
# Run with VS_RES=WxH to pin the window size, VS_SHADOWS=0/1 to force the
# shadow setting, and VS_TAG=name to label the run.

var world = null
var tag = "run"
var frames = 40

func _ready():
	tag = OS.get_environment("VS_TAG")
	if tag == "":
		tag = "run"
	var res = OS.get_environment("VS_RES")
	if res != "":
		var parts = res.split("x")
		if parts.size() == 2:
			OS.set_window_size(Vector2(int(parts[0]), int(parts[1])))
	var fr = OS.get_environment("VS_FRAMES")
	if fr != "":
		frames = int(fr)
	var sh = OS.get_environment("VS_SHADOWS")
	if sh != "":
		Settings.shadows = int(sh)
	var rs = OS.get_environment("VS_RS")
	if rs != "":
		Settings.render_scale_index = int(rs)
		Settings.apply_display()
	Settings.vsync = false
	OS.set_use_vsync(false)
	Engine.target_fps = 0
	print("PERF %s adapter=%s vendor=%s driver=%s" % [tag, VisualServer.get_video_adapter_name(), VisualServer.get_video_adapter_vendor(), OS.get_current_video_driver()])
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _pct(sorted_vals: Array, p: float) -> float:
	if sorted_vals.empty():
		return 0.0
	var i = int(clamp(p * (sorted_vals.size() - 1), 0, sorted_vals.size() - 1))
	return float(sorted_vals[i])

func _avg(values: Array) -> float:
	if values.empty():
		return 0.0
	var s = 0.0
	for v in values:
		s += float(v)
	return s / float(values.size())

func _kill_omnis(node) -> void:
	if node is OmniLight:
		node.visible = false
	for c in node.get_children():
		_kill_omnis(c)

func _count_lights(node, acc: Dictionary) -> void:
	if node is OmniLight:
		acc["omni"] += 1
		if node.shadow_enabled:
			acc["shadow"] += 1
	elif node is SpotLight:
		acc["spot"] += 1
		if node.shadow_enabled:
			acc["shadow"] += 1
	elif node is DirectionalLight:
		acc["dir"] += 1
		if node.shadow_enabled:
			acc["shadow"] += 1
	elif node is MeshInstance:
		acc["mesh"] += 1
		if node.visible:
			acc["mesh_visible"] += 1
	elif node is Light:
		acc["other_light"] += 1
	for c in node.get_children():
		_count_lights(c, acc)

func _sample(label: String, frames: int) -> void:
	var times = []
	var proc = []
	var phys = []
	var draws = 0
	var objs = 0
	var verts = 0
	var n = 0
	var prev = OS.get_ticks_usec()
	for i in range(frames):
		yield(get_tree(), "idle_frame")
		var now = OS.get_ticks_usec()
		times.append((now - prev) / 1000.0)
		prev = now
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if i >= 10:
			draws += int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME))
			objs += int(Performance.get_monitor(Performance.RENDER_OBJECTS_IN_FRAME))
			verts += int(Performance.get_monitor(Performance.RENDER_VERTICES_IN_FRAME))
			n += 1
	var sorted_times = times.duplicate()
	sorted_times.sort()
	var acc = {"omni": 0, "spot": 0, "dir": 0, "shadow": 0, "mesh": 0, "mesh_visible": 0, "other_light": 0}
	_count_lights(get_tree().get_root(), acc)
	n = max(1, n)
	print("PERF %s %s win=%s frame_ms p50=%.2f p95=%.2f max=%.2f fps_p50=%.1f process_ms=%.2f physics_ms=%.2f draw_calls=%d objects=%d vertices=%d vmem_mb=%.1f" % [tag, label, str(OS.get_window_size()), _pct(sorted_times, 0.5), _pct(sorted_times, 0.95), sorted_times[sorted_times.size() - 1], 1000.0 / max(0.01, _pct(sorted_times, 0.5)), _avg(proc), _avg(phys), draws / n, objs / n, verts / n, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("PERF %s %s lights omni=%d spot=%d dir=%d shadow_casters=%d mesh_instances=%d visible=%d" % [tag, label, acc["omni"], acc["spot"], acc["dir"], acc["shadow"], acc["mesh"], acc["mesh_visible"]])

func _shot(name: String) -> void:
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png("user://perf_%s_%s.png" % [tag, name])

func _run():
	yield(get_tree(), "idle_frame")
	GameState.start_new_run(777001)
	var envm = OS.get_environment("VS_ENV")
	if envm == "fogoff" and world._env != null:
		world._env.fog_enabled = false
	elif envm == "skyoff" and world._env != null:
		world._env.background_mode = Environment.BG_COLOR
		world._env.background_color = Color(0.02, 0.025, 0.03)
	if OS.get_environment("VS_SUN") == "off" and world._sun != null:
		world._sun.visible = false
	var lmode = OS.get_environment("VS_LIGHTS")
	if lmode == "off":
		_kill_omnis(get_tree().get_root())
	var mode = OS.get_environment("VS_MAT")
	if mode != "":
		var lib = WorldMaterials.get_library()
		if lib != null:
			var n = 0
			for k in lib.mats.keys():
				var m = lib.mats[k]
				if mode == "unshaded":
					m.flags_unshaded = true
					n += 1
				elif mode == "vertex" and "flags_vertex_lighting" in m:
					m.flags_vertex_lighting = true
					n += 1
				elif mode == "nospec" and m is SpatialMaterial:
					m.metallic_specular = 0.0
					m.roughness = 1.0
					n += 1
				elif mode == "back" and m is SpatialMaterial:
					m.params_cull_mode = SpatialMaterial.CULL_BACK
					n += 1
			print("PERF %s mat_mode=%s applied=%d" % [tag, mode, n])
	for i in range(30):
		yield(get_tree(), "idle_frame")
	if world.player != null and not world.player.flashlight_on:
		world.player.toggle_flashlight()
	for i in range(20):
		yield(get_tree(), "idle_frame")
	var img = get_viewport().get_texture().get_data()
	yield(_sample("ship", frames), "completed")
	_shot("ship")
	print("PERF %s nodes=%d" % [tag, get_tree().get_node_count()])
	VisualServer.set_render_loop_enabled(false)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	yield(_sample("ship_norender", frames), "completed")
	VisualServer.set_render_loop_enabled(true)
	for i in range(10):
		yield(get_tree(), "idle_frame")
	world.launch(2)
	for i in range(60):
		yield(get_tree(), "idle_frame")
	if world.player != null and not world.player.flashlight_on:
		world.player.toggle_flashlight()
	for i in range(20):
		yield(get_tree(), "idle_frame")
	yield(_sample("surface", frames), "completed")
	_shot("surface")
	# Stand outside the ship and look up, so the sky is actually in frame.
	# This leaves the camera pitched and yawed; VS_SKYVIEW=off skips it so the
	# facility is measured from the pose the game itself puts the player in.
	if OS.get_environment("VS_SKYVIEW") != "off" and world.player != null and world.ship != null:
		world.player.teleport(world.ship.spawn_point + Vector3(7, 1, 7), Vector3(0, 0, 1))
		if world.player.camera != null:
			world.player.camera.rotation_degrees = Vector3(18, 140, 0)
		for i in range(20):
			yield(get_tree(), "idle_frame")
		_shot("sky_view")
	world.enter_facility(false)
	for i in range(50):
		yield(get_tree(), "idle_frame")
	if world.player != null and not world.player.flashlight_on:
		world.player.toggle_flashlight()
	for i in range(20):
		yield(get_tree().create_timer(0.1), "timeout")
	yield(_sample("facility", frames), "completed")
	_shot("facility")
	print("PERF %s facility gen_seed=%d monsters=%d chunks=%d culled=%d" % [tag, world.last_gen_seed, world.monsters.size(), world.culler.chunks.size(), world.culler.culled])
	OS.exit_code = 0
	get_tree().quit(0)
