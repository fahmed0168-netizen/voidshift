extends Control
# Draws the crew monitor: ship, facility entrance and every crew member.

var world_ref = null

func _ready():
	set_process(true)

func _process(_delta):
	update()

func _draw():
	draw_rect(Rect2(0, 0, 256, 144), Color(0.02, 0.05, 0.06, 1.0))
	# grid
	for i in range(1, 8):
		draw_line(Vector2(i * 32, 0), Vector2(i * 32, 144), Color(0.1, 0.35, 0.3, 0.35), 1.0)
	for i in range(1, 4):
		draw_line(Vector2(0, i * 36), Vector2(256, i * 36), Color(0.1, 0.35, 0.3, 0.35), 1.0)
	if world_ref == null or world_ref.player == null:
		return
	var origin: Vector2 = Vector2(128, 100)
	# ship marker
	draw_rect(Rect2(origin.x - 8, origin.y - 5, 16, 10), Color(0.3, 0.9, 0.8, 0.9))
	if world_ref.surface != null:
		var air: Vector3 = world_ref.surface.airlock_position
		var scale = 1.4
		var p = origin + Vector2(air.x - 0.0, air.z - 4.2) * scale
		draw_line(origin, p, Color(0.25, 0.5, 0.45, 0.8), 1.0)
		draw_rect(Rect2(p.x - 3, p.y - 3, 6, 6), Color(0.9, 0.5, 0.2, 0.95))
	# crew dot
	var player = world_ref.player
	var pp: Vector3 = player.global_transform.origin
	if world_ref.phase == "facility":
		draw_circle(origin + Vector2(0, 0), 3.0, Color(0.9, 0.9, 0.95, 1.0))
		draw_string(get_font("font"), Vector2(8, 18), "SIGNAL LOST - FACILITY", Color(0.9, 0.3, 0.25))
	else:
		var rel = Vector2(pp.x - 0.0, pp.z - 4.2) * 1.4
		draw_circle(origin + rel, 3.0, Color(0.9, 0.95, 1.0, 1.0))
		draw_string(get_font("font"), Vector2(8, 18), "CREW: 1 ACTIVE", Color(0.45, 0.9, 0.8))
	var hh: int = GameState.days_left
	draw_string(get_font("font"), Vector2(8, 136), "QUOTA %d  DAYS %d" % [GameState.quota - GameState.sold_this_cycle, hh], Color(0.45, 0.9, 0.8))
