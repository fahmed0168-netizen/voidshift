extends Reference
# Batches static geometry into one ArrayMesh per material key.
# A whole facility level ends up as a handful of draw calls instead of one per
# wall tile, which is what keeps this playable on a GT 210.
class_name MeshBuilder

var _tools = {}          # material key -> SurfaceTool
var _collision = SurfaceTool.new()
var _order = []
var tri_count = 0

func _init():
	_collision.begin(Mesh.PRIMITIVE_TRIANGLES)

func _tool(mat: String) -> SurfaceTool:
	if not _tools.has(mat):
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
		_order.append(mat)
	return _tools[mat]

func add_quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, mat: String, uv_scale: float = 1.0, collide: bool = true, flip_winding: bool = false) -> void:
	var normal = (p1 - p0).cross(p3 - p0).normalized()
	var st = _tool(mat)
	var u0 = Vector2(0, 0)
	var u1 = Vector2(p0.distance_to(p1) / uv_scale, 0)
	var u2 = Vector2(p0.distance_to(p1) / uv_scale, p0.distance_to(p3) / uv_scale)
	var u3 = Vector2(0, p0.distance_to(p3) / uv_scale)
	if flip_winding:
		_emit(st, p0, p2, p1, normal, u0, u2, u1)
		_emit(st, p0, p3, p2, normal, u0, u3, u2)
	else:
		_emit(st, p0, p1, p2, normal, u0, u1, u2)
		_emit(st, p0, p2, p3, normal, u0, u2, u3)
	if collide:
		_collide(p0, p1, p2)
		_collide(p0, p2, p3)
	tri_count += 2

func _emit(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	st.add_normal(n)
	st.add_uv(ua)
	st.add_vertex(a)
	st.add_normal(n)
	st.add_uv(ub)
	st.add_vertex(b)
	st.add_normal(n)
	st.add_uv(uc)
	st.add_vertex(c)

func _collide(a: Vector3, b: Vector3, c: Vector3) -> void:
	_collision.add_vertex(a)
	_collision.add_vertex(b)
	_collision.add_vertex(c)

# faces: bitmask 1=+X 2=-X 4=+Y 8=-Y 16=+Z 32=-Z
const ALL_FACES := 63
const NO_BOTTOM := 55

func add_box(center: Vector3, size: Vector3, mat: String, uv_scale: float = 1.0, faces: int = ALL_FACES, collide: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var h = size * 0.5
	# Corner order matches the six face quads below, so a rotated box keeps the
	# same winding and add_quad still derives an outward normal.
	var c = [
		Vector3(center.x - h.x, center.y - h.y, center.z + h.z),
		Vector3(center.x + h.x, center.y - h.y, center.z + h.z),
		Vector3(center.x + h.x, center.y + h.y, center.z + h.z),
		Vector3(center.x - h.x, center.y + h.y, center.z + h.z),
		Vector3(center.x + h.x, center.y - h.y, center.z - h.z),
		Vector3(center.x - h.x, center.y - h.y, center.z - h.z),
		Vector3(center.x - h.x, center.y + h.y, center.z - h.z),
		Vector3(center.x + h.x, center.y + h.y, center.z - h.z),
	]
	if rot_deg != Vector3.ZERO:
		# Same YXZ order Godot uses for rotation_degrees.
		var basis = Basis(Vector3(0, 1, 0), deg2rad(rot_deg.y)) * Basis(Vector3(1, 0, 0), deg2rad(rot_deg.x)) * Basis(Vector3(0, 0, 1), deg2rad(rot_deg.z))
		for i in range(c.size()):
			c[i] = center + basis.xform(c[i] - center)
	# Winding flipped for boxes: the corner order above walks each face
	# counter-clockwise as seen from outside, which Godot treats as the back face.
	# Unflipped, every box drew its far inside surface instead of its outside, so a
	# box with a culling material rendered black and looked see-through.
	if faces & 16:
		add_quad(c[0], c[1], c[2], c[3], mat, uv_scale, collide, true)
	if faces & 32:
		add_quad(c[4], c[5], c[6], c[7], mat, uv_scale, collide, true)
	if faces & 1:
		add_quad(c[1], c[4], c[7], c[2], mat, uv_scale, collide, true)
	if faces & 2:
		add_quad(c[5], c[0], c[3], c[6], mat, uv_scale, collide, true)
	if faces & 4:
		add_quad(c[3], c[2], c[7], c[6], mat, uv_scale, collide, true)
	if faces & 8:
		add_quad(c[5], c[4], c[1], c[0], mat, uv_scale, collide, true)

func add_cylinder(center: Vector3, radius: float, height: float, segments: int, mat: String, uv_scale: float = 1.0, collide: bool = true) -> void:
	var st = _tool(mat)
	var y0 = center.y
	var y1 = center.y + height
	for i in range(segments):
		var a0 = float(i) / segments * TAU
		var a1 = float(i + 1) / segments * TAU
		var p0 = Vector3(center.x + cos(a0) * radius, y0, center.z + sin(a0) * radius)
		var p1 = Vector3(center.x + cos(a1) * radius, y0, center.z + sin(a1) * radius)
		var p2 = Vector3(p1.x, y1, p1.z)
		var p3 = Vector3(p0.x, y1, p0.z)
		var n = Vector3(cos(a0 + (a1 - a0) * 0.5), 0, sin(a0 + (a1 - a0) * 0.5))
		var ua = Vector2(float(i) / segments, 0)
		var ub = Vector2(float(i + 1) / segments, 0)
		var uc = Vector2(float(i + 1) / segments, height / uv_scale)
		var ud = Vector2(float(i) / segments, height / uv_scale)
		_emit(st, p0, p1, p2, n, ua, ub, uc)
		_emit(st, p0, p2, p3, n, ua, uc, ud)
		if collide:
			_collide(p0, p1, p2)
			_collide(p0, p2, p3)
		tri_count += 2

func commit(parent: Node, materials: Dictionary) -> Spatial:
	var root = Spatial.new()
	root.name = "Geometry"
	parent.add_child(root)
	for mat_key in _order:
		var st: SurfaceTool = _tools[mat_key]
		var mesh = st.commit()
		if mesh == null:
			continue
		var mi = MeshInstance.new()
		mi.name = "Mesh_" + String(mat_key)
		mi.mesh = mesh
		var mat = materials.get(mat_key, null)
		if mat != null:
			mi.material_override = mat
		mi.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_ON if String(mat_key) != "ceiling" else MeshInstance.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root

func commit_collision(parent: Node) -> StaticBody:
	var body = StaticBody.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	var mesh = _collision.commit()
	if mesh == null:
		parent.add_child(body)
		return body
	var shape = mesh.create_trimesh_shape()
	var cs = CollisionShape.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body
