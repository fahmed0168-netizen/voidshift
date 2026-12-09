extends Control
# One design space for every screen in the game.
#
# The whole interface is authored in a fixed 1280x720 space, and that space is
# scaled as a single image to fit the canvas the game is drawing into (the
# render scale setting shrinks that canvas). Nothing inside negotiates a size:
# no anchors, no size flags, no containers, no per-panel min(design, canvas).
# One factor, one transform. A screen that fits design space fits the screen at
# every render scale and every window size, so horizontal overflow is not
# clamped away per panel, it cannot happen.

const DESIGN := Vector2(1280, 720)

var scale_factor := 1.0

func _ready() -> void:
	rect_pivot_offset = Vector2.ZERO
	rect_position = Vector2.ZERO
	rect_size = DESIGN
	add_to_group("design_canvas")
	var vp = get_viewport()
	if vp != null and not vp.is_connected("size_changed", self, "_on_viewport_resized"):
		vp.connect("size_changed", self, "_on_viewport_resized")
	fit()

func _on_viewport_resized() -> void:
	fit()

func fit() -> void:
	var c := DESIGN
	var vp = get_viewport()
	if vp != null:
		c = vp.get_visible_rect().size
	if c.x < 2.0 or c.y < 2.0:
		c = DESIGN
	scale_factor = min(c.x / DESIGN.x, c.y / DESIGN.y)
	rect_scale = Vector2(scale_factor, scale_factor)
	rect_position = Vector2(floor((c.x - DESIGN.x * scale_factor) * 0.5), floor((c.y - DESIGN.y * scale_factor) * 0.5))
