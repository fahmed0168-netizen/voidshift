extends Reference
# Absolute placement in design space. Screens stack boxes at known coordinates
# instead of asking a container to work out sizes: the design space is a fixed
# 1280x720, so the numbers are stable and no child can push a panel wider than
# the space it was drawn for.

var node: Control
var x := 0.0
var y := 0.0
var w := 0.0
var gap := 8.0
var lowest := 0.0

func _init(parent: Control, x0: float, y0: float, w0: float, gap0: float = 8.0) -> void:
	node = parent
	x = x0
	y = y0
	w = w0
	gap = gap0
	lowest = y0

# Place a control at an absolute design position and size.
static func at(c: Control, px: float, py: float, pw: float, ph: float) -> Control:
	c.rect_position = Vector2(px, py)
	# Width first: an autowrap label measures its height at the width it has, so
	# setting both at once makes it wrap at zero width and inflate to a column of
	# one word per line.
	c.rect_size = Vector2(pw, 0)
	c.rect_size = Vector2(pw, ph)
	return c

# A wrapping label: autowrap has to be switched on after the label knows its
# width, or Godot measures the text at zero width and the label inflates to a
# column one word wide.
static func autowrap(c: Control, px: float, py: float, pw: float, ph: float) -> Control:
	c.rect_size = Vector2(pw, ph)
	c.autowrap = true
	return at(c, px, py, pw, ph)

# One line of text at a font size, with the line box it needs.
static func line_h(size: int) -> float:
	return float(int(size * 1.35) + 4)

# A button at a font size: text line plus the stylebox's 7px top and bottom.
static func button_h(size: int) -> float:
	return float(int(size * 1.35) + 18)

func add(c: Control, h: float) -> Control:
	node.add_child(c)
	at(c, x, y, w, h)
	y += h + gap
	lowest = max(lowest, y - gap)
	return c

func add_w(c: Control, cw: float, h: float) -> Control:
	node.add_child(c)
	at(c, x, y, cw, h)
	y += h + gap
	lowest = max(lowest, y - gap)
	return c

# A row of boxes at the stack cursor: each item is [control, x offset, width].
func row(items: Array, h: float) -> void:
	for it in items:
		var c = it[0]
		node.add_child(c)
		at(c, x + float(it[1]), y, float(it[2]), h)
	y += h + gap
	lowest = max(lowest, y - gap)

func skip(h: float) -> void:
	y += h

func bottom() -> float:
	return lowest
