extends Reference
# Shared look for every VOIDSHIFT screen: fonts, panels, buttons, colours.
class_name UIKit

const FONT_MAIN := "res://assets/fonts/Rajdhani-Medium.ttf"
const FONT_BOLD := "res://assets/fonts/Rajdhani-SemiBold.ttf"
const FONT_MONO := "res://assets/fonts/ShareTechMono-Regular.ttf"

const ACCENT := Color(0.38, 0.92, 0.84)
const ACCENT_DIM := Color(0.18, 0.45, 0.42)
const WARN := Color(0.95, 0.68, 0.28)
const DANGER := Color(0.92, 0.28, 0.24)
const TEXT := Color(0.86, 0.9, 0.9)
const TEXT_DIM := Color(0.55, 0.62, 0.63)
const BG := Color(0.03, 0.045, 0.055, 0.92)
const BG_SOLID := Color(0.02, 0.03, 0.04, 0.97)

static func font(size: int, mono: bool = false, bold: bool = false) -> DynamicFont:
	var f = DynamicFont.new()
	if mono:
		f.font_data = load(FONT_MONO)
	elif bold:
		f.font_data = load(FONT_BOLD)
	else:
		f.font_data = load(FONT_MAIN)
	f.size = size
	f.use_filter = true
	return f

static func label(text: String, size: int = 18, color: Color = TEXT, mono: bool = false, bold: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_font_override("font", font(size, mono, bold))
	l.add_color_override("font_color", color)
	return l

static func panel_style(bg: Color = BG, border: Color = ACCENT_DIM, border_width: int = 1) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

static func button(text: String, size: int = 18, accent: Color = ACCENT) -> Button:
	var b = Button.new()
	b.text = text
	b.add_font_override("font", font(size, false, true))
	b.add_color_override("font_color", TEXT)
	b.add_color_override("font_color_hover", accent)
	b.add_color_override("font_color_pressed", accent)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.09, 0.1, 0.95)
	normal.border_color = Color(0.2, 0.3, 0.32)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7
	var hover = normal.duplicate()
	hover.bg_color = Color(0.1, 0.16, 0.17, 0.98)
	hover.border_color = accent
	var pressed = normal.duplicate()
	pressed.bg_color = Color(0.16, 0.24, 0.24, 1.0)
	var disabled = normal.duplicate()
	disabled.bg_color = Color(0.05, 0.06, 0.07, 0.6)
	disabled.border_color = Color(0.15, 0.17, 0.18)
	b.add_stylebox_override("normal", normal)
	b.add_stylebox_override("hover", hover)
	b.add_stylebox_override("pressed", pressed)
	b.add_stylebox_override("disabled", disabled)
	b.add_stylebox_override("focus", hover)
	return b

static func panel(bg: Color = BG, border: Color = ACCENT_DIM) -> Panel:
	var p = Panel.new()
	p.add_stylebox_override("panel", panel_style(bg, border))
	return p

static func bar(fill: Color, height: int = 10) -> ProgressBar:
	var pb = ProgressBar.new()
	pb.percent_visible = false
	pb.rect_min_size = Vector2(220, height)
	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.07, 0.08, 0.9)
	bg.border_color = Color(0.15, 0.2, 0.21)
	bg.set_border_width_all(1)
	var fg = StyleBoxFlat.new()
	fg.bg_color = fill
	pb.add_stylebox_override("bg", bg)
	pb.add_stylebox_override("fg", fg)
	pb.max_value = 100.0
	pb.value = 100.0
	return pb

static func checkbox(text: String, size: int, on: bool) -> CheckBox:
	var c = CheckBox.new()
	c.text = text
	c.pressed = on
	c.add_font_override("font", font(size))
	return c

static func option(names: Array, selected: int, size: int = 18) -> OptionButton:
	var o = OptionButton.new()
	o.add_font_override("font", font(size))
	for i in range(names.size()):
		o.add_item(String(names[i]), i)
	o.selected = int(clamp(selected, 0, names.size() - 1))
	return o

static func slider(value: float, minv: float, maxv: float, width: float) -> HSlider:
	var s = HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = 0.01
	s.value = clamp(value, minv, maxv)
	s.rect_min_size = Vector2(width, 20)
	return s

static func field(text: String, width: float) -> LineEdit:
	var f = LineEdit.new()
	f.text = text
	f.rect_min_size = Vector2(width, 30)
	return f

static func spacer(h: int) -> Control:
	var c = Control.new()
	c.rect_min_size = Vector2(0, h)
	return c

static func hsep() -> Control:
	var c = Control.new()
	c.rect_min_size = Vector2(12, 1)
	return c
