extends Node
# Room-level frustum culling. The facility is merged into chunks of cells, and
# any chunk whose bounds are outside the camera frustum is not drawn. Collision
# bodies stay live either way, so a room you cannot see is still a room you can
# walk into.

const INTERVAL := 0.1

var camera = null
var chunks = []
var facility_root = null
var enabled := true
var culled := 0
# Chunks further away than the fog can show are not worth drawing either.
var max_distance := 60.0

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
	# Give the transforms one frame to settle before trusting the bounds.
	if _frames < 2:
		return
	if camera == null or not is_instance_valid(camera):
		return
	if facility_root != null and is_instance_valid(facility_root) and not facility_root.visible:
		return
	var planes = camera.get_frustum()
	var cam_pos: Vector3 = camera.global_transform.origin
	var hidden := 0
	for entry in chunks:
		var node = entry["node"]
		if not is_instance_valid(node):
			continue
		# Whatever room the camera is standing in is always drawn, even if a
		# bound is off by a little.
		var centre: Vector3 = entry["aabb"].position + entry["aabb"].size * 0.5
		var near_enough: bool = centre.distance_to(cam_pos) <= max_distance
		var inside: bool = entry["aabb"].has_point(cam_pos) or (near_enough and aabb_visible(entry["aabb"], planes))
		node.visible = inside
		if not inside:
			hidden += 1
	culled = hidden

# Public so the tests can check the test itself without a live facility.
func aabb_visible(box: AABB, planes: Array) -> bool:
	for p in planes:
		var n: Vector3 = p.normal
		var far = Vector3(
			box.position.x + box.size.x if n.x > 0.0 else box.position.x,
			box.position.y + box.size.y if n.y > 0.0 else box.position.y,
			box.position.z + box.size.z if n.z > 0.0 else box.position.z)
		if p.is_point_over(far):
			return false
	return true
