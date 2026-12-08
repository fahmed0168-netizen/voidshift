extends Reference
# Helper that gives any Spatial an interaction proxy on the "interact" physics
# layer, so the player's look-ray can find it without a second collision world.
class_name Interactable

const LAYER := 16

static func attach(node: Spatial, size: Vector3, offset: Vector3 = Vector3.ZERO) -> StaticBody:
	var body = StaticBody.new()
	body.name = "InteractProxy"
	body.collision_layer = LAYER
	body.collision_mask = 0
	var shape = CollisionShape.new()
	var box = BoxShape.new()
	box.extents = size * 0.5
	shape.shape = box
	shape.translation = offset
	body.add_child(shape)
	body.set_meta("owner_node", node)
	node.add_child(body)
	return body
