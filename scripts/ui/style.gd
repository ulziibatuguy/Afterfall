class_name UIStyle
extends RefCounted
## One look for every menu: dark ink panels with amber rules.

static func box(fill: Color, border: Color, width := 2, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	var cream := Color(0.95, 0.9, 0.8)
	var amber := Color(0.87, 0.58, 0.28)
	t.default_font_size = 22
	t.set_stylebox("panel", "PanelContainer", box(Color(0.08, 0.06, 0.1, 0.92), amber.darkened(0.3), 2, 22))
	t.set_stylebox("normal", "Button", box(Color(0.16, 0.12, 0.17, 0.95), amber.darkened(0.4), 2, 10))
	t.set_stylebox("hover", "Button", box(Color(0.24, 0.17, 0.2, 0.95), amber, 2, 10))
	t.set_stylebox("pressed", "Button", box(Color(0.62, 0.36, 0.17, 0.95), amber, 2, 10))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.1, 0.13, 0.7), Color(0.3, 0.27, 0.3), 2, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.04, 0.07), amber.darkened(0.4), 2, 8))
	t.set_color("font_color", "Button", cream)
	t.set_color("font_hover_color", "Button", cream)
	t.set_color("font_color", "Label", cream)
	return t
