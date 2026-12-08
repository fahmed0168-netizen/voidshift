extends Node
var world = null

func _ready():
	world = load("res://scenes/World.tscn").instance()
	add_child(world)
	call_deferred("_run")

func _run():
	yield(get_tree(), "idle_frame")
	world.launch(0)
	for i in range(20):
		yield(get_tree(), "idle_frame")
	print("DBG root_visible=", world.facility.root.visible, " chunks=", world.facility.chunks.size())
	if world.culler != null:
		print("DBG culler_chunks=", world.culler.chunks.size())
	world.enter_facility(false)
	for i in range(60):
		yield(get_tree(), "physics_frame")
	var p = world.player
	print("DBG player pos=", p.global_transform.origin, " on_floor=", p.is_on_floor(), " dead=", p.dead)
	var vis = 0
	var tot = 0
	for entry in world.culler.chunks:
		tot += 1
		if is_instance_valid(entry["node"]) and entry["node"].visible:
			vis += 1
	print("DBG visible=", vis, "/", tot, " culled=", world.culler.culled)
	if tot > 0:
		var b = world.culler.chunks[0]["aabb"]
		print("DBG b0pos=", b.position, " b0size=", b.size, " cam=", p.camera.global_transform.origin)
	OS.exit_code = 0
	get_tree().quit(0)
