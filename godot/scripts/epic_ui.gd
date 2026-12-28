class_name EpicUI
extends RefCounted
## The look shared by every menu screen: gold lettering, dark glass, thin gold lines.

const GOLD := Color(0.96, 0.80, 0.45)
const IVORY := Color(0.95, 0.90, 0.80)
const MUTED := Color(0.82, 0.74, 0.62)
const YOU := Color(0.36, 0.82, 0.58)
const FOE := Color(0.95, 0.36, 0.28)
const TITLE_FONT := preload("res://assets/fonts/font_title.ttf")


static func box(bg: Color, border: Color, width := 1, radius := 4, pad := Vector2(14, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func glass(pad := Vector2(18, 14)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.05, 0.03, 0.035, 0.66), Color(GOLD, 0.30), 1, 5, pad))
	return p


static func text(s: String, size: int, color := IVORY, title := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", TITLE_FONT if title else ThemeDB.fallback_font)
	return l


## Large lettering in hammered gold.
static func gold(s: String, size: int) -> Label:
	var l := text(s, size, Color.WHITE, true)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.01, 0.75))
	l.remove_theme_color_override("font_shadow_color")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/gold_title.gdshader")
	m.set_shader_parameter("height", size * 1.33)
	l.material = m
	return l


static func button(s: String, primary := false, size := Vector2(200, 50)) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = size
	b.add_theme_font_override("font", TITLE_FONT)
	b.add_theme_font_size_override("font_size", 21 if primary else 16)
	if primary:
		var ink := Color(0.16, 0.07, 0.02)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, ink)
		b.add_theme_color_override("font_disabled_color", Color(MUTED, 0.45))
		b.add_theme_stylebox_override("normal", box(Color(0.88, 0.64, 0.26), Color(1.0, 0.90, 0.62), 1))
		b.add_theme_stylebox_override("hover", box(Color(0.98, 0.77, 0.38), Color(1.0, 0.96, 0.80), 2))
		b.add_theme_stylebox_override("pressed", box(Color(0.74, 0.50, 0.18), Color(1.0, 0.90, 0.62), 2))
	else:
		b.add_theme_color_override("font_color", IVORY)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.add_theme_color_override("font_focus_color", IVORY)
		b.add_theme_color_override("font_disabled_color", Color(MUTED, 0.45))
		b.add_theme_stylebox_override("normal", box(Color(0.05, 0.03, 0.035, 0.66), Color(GOLD, 0.45)))
		b.add_theme_stylebox_override("hover", box(Color(0.32, 0.17, 0.06, 0.85), GOLD))
		b.add_theme_stylebox_override("pressed", box(Color(0.45, 0.25, 0.08, 0.92), GOLD, 2))
	b.add_theme_stylebox_override("disabled", box(Color(0.05, 0.03, 0.035, 0.55), Color(MUTED, 0.22)))
	var ring := box(Color.TRANSPARENT, Color(1.0, 0.93, 0.72), 2)
	ring.draw_center = false
	ring.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus", ring)
	return b


static func field(hint: String, size := Vector2(200, 46)) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.custom_minimum_size = size
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_color_override("font_color", IVORY)
	e.add_theme_color_override("font_placeholder_color", Color(MUTED, 0.55))
	e.add_theme_stylebox_override("normal", box(Color(0.02, 0.012, 0.015, 0.75), Color(GOLD, 0.35)))
	e.add_theme_stylebox_override("focus", box(Color(0.02, 0.012, 0.015, 0.9), GOLD, 2))
	return e


static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
