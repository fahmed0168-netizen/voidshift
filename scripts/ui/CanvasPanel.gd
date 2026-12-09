extends Panel
# A panel authored at a fixed pixel size that has to survive the frame being
# drawn smaller than it was designed for: the whole game is drawn into a canvas
# the render scale setting shrinks, so at 50% a 600x640 panel hangs off the
# screen. Cap the panel to the canvas and re-cap it when the canvas changes.
#
# Sized through the margins rather than rect_size: with centre anchors, setting
# rect_size fights the anchors and the panel comes out at half the size.

var desired = Vector2(600, 640)

func setup(size_wanted: Vector2) -> void:
	desired = size_wanted
	add_to_group("canvas_panels")
	set_anchors_and_margins_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	_apply(desired)

func refit() -> void:
	if not is_inside_tree():
		return
	var canvas = get_viewport_rect().size
	_apply(Vector2(min(desired.x, canvas.x - 48.0), min(desired.y, canvas.y - 48.0)))

func _apply(size_wanted: Vector2) -> void:
	rect_min_size = size_wanted
	margin_left = -size_wanted.x * 0.5
	margin_right = size_wanted.x * 0.5
	margin_top = -size_wanted.y * 0.5
	margin_bottom = size_wanted.y * 0.5
