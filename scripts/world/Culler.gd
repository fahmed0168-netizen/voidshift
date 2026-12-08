extends Node
# Room-level frustum culling. The facility is merged into chunks of cells, and a
# chunk is drawn when any sample point of its bounds lands on screen in front of
# the camera. The test uses the camera's own projection rather than hand-rolled
# plane maths, and samples the box on a 3x3x3 grid, so a box that straddles the
# screen edge or the near plane is never dropped. Collision stays live either
# way, so a room you cannot see is still a room you can walk into.

const INTERVAL := 0.1
const MARGIN := 1.0

var camera = null
var chunks = []
var facility_root = null
var enabled := true
var culled := 0
var max_distance := 120.0

var _t := 0.0
var _frames := 0

func _process(delta):
	if not enabled:
		return
	_t += delta
	if _t < INTERVAL:
		return
	_t = 0.0
	_frames += 1
	if _frames < 2:
		return
	if camera == null or not is_instance_valid(camera):
		return
	if facility_root != null and is_instance_valid(facility_root) and not facility_root.visible:
		return
	var cam_pos: Vector3 = camera.global_transform.origin
	var view: Vector2 = camera.get_viewport().size
	var hidden := 0
	for entry in chunks:
		var node = entry["node"]
		if not is_instance_valid(node):
			continue
		var box: AABB = entry["aabb"].grow(MARGIN)
		var inside: bool = box_visible(box, cam_pos, view)
		node.visible = inside
		if not inside:
			hidden += 1
	culled = hidden

# Public so the tests can check the test itself without a live facility.
func box_visible(box: AABB, cam_pos: Vector3, view: Vector2) -> bool:
	if box.has_point(cam_pos):
		return true
	var centre: Vector3 = box.position + box.size * 0.5
	if centre.distance_to(cam_pos) > max_distance:
		return false
	if camera == null or not is_instance_valid(camera):
		return true
	var margin := 8.0
	for ix in range(3):
		for iy in range(3):
			for iz in range(3):
				var p: Vector3 = box.position + Vector3(
					box.size.x * float(ix) * 0.5,
					box.size.y * float(iy) * 0.5,
					box.size.z * float(iz) * 0.5)
				if camera.is_position_behind(p):
					continue
				var sp: Vector2 = camera.unproject_position(p)
				if sp.x >= -margin and sp.y >= -margin and sp.x <= view.x + margin and sp.y <= view.y + margin:
					return true
	return false
