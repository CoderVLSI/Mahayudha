class_name MenuItem
extends Button
## One line of the main menu: carved lettering that lights up and slides out when chosen.

const GOLD := Color(0.98, 0.83, 0.48)
const IVORY := Color(0.93, 0.88, 0.78)

var label := ""
var big := false
var _on := 0.0


static func make(text_: String, big_: bool) -> MenuItem:
	var b := MenuItem.new()
	b.label = text_
	b.name = text_.to_pascal_case()
	b.big = big_
	b.flat = true
	b.custom_minimum_size = Vector2(430, 62 if big_ else 50)
	b.focus_mode = Control.FOCUS_ALL
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.mouse_entered.connect(b.grab_focus)
	return b


func _process(delta: float) -> void:
	var goal := 1.0 if has_focus() else 0.0
	if _on != goal:
		_on = move_toward(_on, goal, delta * 6.0)
		queue_redraw()


func _draw() -> void:
	var e := smoothstep(0.0, 1.0, _on)
	var h := size.y
	var press := 0.25 if button_pressed or is_pressed() else 0.0
	if e > 0.0:
		var a := Color(0.95, 0.55, 0.16, (0.42 + press) * e)
		var clear := Color(a, 0.0)
		var w := size.x * (0.55 + 0.45 * e)
		draw_polygon(PackedVector2Array([Vector2(0, 3), Vector2(w, 3), Vector2(w, h - 3), Vector2(0, h - 3)]), PackedColorArray([a, clear, clear, a]))
		for y in [3.0, h - 3.0]:
			draw_polygon(PackedVector2Array([Vector2(0, y - 0.75), Vector2(w, y - 0.75), Vector2(w, y + 0.75), Vector2(0, y + 0.75)]), PackedColorArray([Color(GOLD, e), Color(GOLD, 0), Color(GOLD, 0), Color(GOLD, e)]))
		var c := Vector2(0, h * 0.5)
		var r := 8.0 * e
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r * 1.5), c + Vector2(r, 0), c + Vector2(0, r * 1.5)]), GOLD)
	var font := load("res://assets/fonts/font_title.ttf") as Font
	var fs := 32 if big else 23
	var at := Vector2(10.0 + 18.0 * e, h * 0.5 + font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.5)
	draw_string_outline(font, at + Vector2(0, 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.05, 0.02, 0.01, 0.55))
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, IVORY.lerp(Color(1.0, 0.93, 0.72), e))
