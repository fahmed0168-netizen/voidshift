extends Node
# Room-level frustum culling. The facility is merged into chunks of cells, and a
# chunk is drawn only when its bounds (grown a little, so a wall that pokes past
# its own chunk is never dropped) touch the camera frustum. Collision stays live
# either way, so a room you cannot see is still a room you can walk into.

const INTERVAL := 0.1
const MARGIN := 2.0

var camera = null
var chunks = []
var facility_root = null
# Off by default: the frustum test still drops a sliver of geometry that is
# in view in some layouts, so it ships disabled until that is fixed.
var enabled := false
var culled := 0
var max_distance := 1000.0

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
	var planes = camera.get_frustum()
	var hidden := 0
	for entry in chunks:
		var node = entry["node"]
		if not is_instance_valid(node):
			continue
		var box: AABB = entry["aabb"].grow(MARGIN)
		var inside: bool = box.has_point(cam_pos) or aabb_visible(box, planes, cam_pos)
		node.visible = inside
		if not inside:
			hidden += 1
	culled = hidden

# Public so the tests can check the test itself without a live facility.
func aabb_visible(box: AABB, planes: Array, cam_pos: Vector3) -> bool:
	var centre: Vector3 = box.position + box.size * 0.5
	if centre.distance_to(cam_pos) > max_distance:
		return false
	for p in planes:
		var n: Vector3 = p.normal
		var far = Vector3(
			box.position.x + box.size.x if n.x > 0.0 else box.position.x,
			box.position.y + box.size.y if n.y > 0.0 else box.position.y,
			box.position.z + box.size.z if n.z > 0.0 else box.position.z)
		if p.is_point_over(far):
			return false
	return true
