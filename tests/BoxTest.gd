extends Spatial
# One frame of three plain boxes under one lamp: does MeshBuilder.add_box come out
# front-facing? If the boxes render black here, the winding is inverted.
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")

func _ready():
	var lib = MaterialLibrary.new()
	WorldMaterials.set_library(lib)
	var mb = MeshBuilder.new()
	mb.add_box(Vector3(-2.4, 0.5, 0), Vector3(1.6, 1.0, 1.6), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6), "wall", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(2.4, 0.5, 0), Vector3(1.6, 1.0, 1.6), "floor", 1.0, MeshBuilder.ALL_FACES, false)
	mb.commit(self, lib.mats)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.07)
	env.ambient_light_color = Color(0.3, 0.3, 0.35)
	env.ambient_light_energy = 0.4
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var lamp = OmniLight.new()
	lamp.translation = Vector3(0, 3.2, 2.6)
	lamp.omni_range = 14.0
	lamp.light_energy = 2.0
	add_child(lamp)
	var cam = Camera.new()
	cam.translation = Vector3(0, 1.6, 5.4)
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0, 0.5, 0), Vector3.UP)
	call_deferred("_shot")

func _shot():
	for i in range(8):
		yield(get_tree(), "idle_frame")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	print("SHOT boxtest ", img.save_png("user://boxtest.png"))
	get_tree().quit(0)
