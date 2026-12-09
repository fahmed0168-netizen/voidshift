extends Spatial
# Isolates one question: in this build, does a Viewport render to a texture that
# a TextureRect can show, and does a ViewportContainer show it? Two viewports,
# same content, side by side. Update mode and size are set AFTER the viewport
# enters the tree, which is the difference from the first attempt.

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 0
	add_child(layer)

	var vpA = _make_viewport()
	add_child(vpA)
	vpA.size = Vector2(320, 180)
	vpA.render_target_update_mode = Viewport.UPDATE_ALWAYS

	var rect = TextureRect.new()
	rect.expand = true
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.rect_position = Vector2(0, 0)
	rect.rect_size = Vector2(640, 360)
	var tex = ViewportTexture.new()
	tex.viewport_path = vpA.get_path()
	rect.texture = tex
	layer.add_child(rect)

	var vc = ViewportContainer.new()
	vc.stretch = true
	vc.rect_position = Vector2(640, 0)
	vc.rect_size = Vector2(640, 360)
	var vpB = _make_viewport()
	vc.add_child(vpB)
	layer.add_child(vc)
	vpB.size = Vector2(320, 180)
	vpB.render_target_update_mode = Viewport.UPDATE_ALWAYS

	call_deferred("_run", vpA, vpB, rect, vc)

func _make_viewport():
	var vp = Viewport.new()
	vp.own_world = true
	vp.usage = Viewport.USAGE_3D
	vp.msaa = Viewport.MSAA_DISABLED
	vp.hdr = false
	vp.transparent_bg = false
	var cam = Camera.new()
	cam.translation = Vector3(0, 0, 2.2)
	cam.current = true
	vp.add_child(cam)
	var mi = MeshInstance.new()
	var mesh = CubeMesh.new()
	mesh.size = Vector3(0.9, 0.9, 0.9)
	mi.mesh = mesh
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.9, 0.35, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.35, 0.1)
	mat.emission_energy = 0.8
	mi.material_override = mat
	vp.add_child(mi)
	var light = DirectionalLight.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	vp.add_child(light)
	return vp

func _run(vpA, vpB, rect, vc):
	for i in range(30):
		yield(get_tree(), "idle_frame")
	var imgA = vpA.get_texture().get_data()
	imgA.lock()
	var a = imgA.get_pixel(160, 90)
	imgA.unlock()
	var imgB = vpB.get_texture().get_data()
	imgB.lock()
	var b = imgB.get_pixel(160, 90)
	imgB.unlock()
	print("RTT A centre=%s size=%s | B centre=%s size=%s | rect_size=%s vc_size=%s | A mode=%d B mode=%d" % [
		str(a), str(imgA.get_size()), str(b), str(imgB.get_size()),
		str(rect.rect_size), str(vc.rect_size),
		vpA.render_target_update_mode, vpB.render_target_update_mode])
	var shot = get_viewport().get_texture().get_data()
	shot.flip_y()
	shot.save_png("user://rtt_probe.png")
	get_tree().quit(0)
