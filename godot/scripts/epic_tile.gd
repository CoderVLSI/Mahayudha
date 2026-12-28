class_name EpicTile
extends Button
## A framed picture to pick: a hero's face or an astra. Lifts and lights up under the pointer.

var picture: Texture2D = null
var badge := ""
var badge_color := EpicUI.GOLD
var chosen := false
var tint := EpicUI.GOLD
var _lift := 0.0


static func make(pic: Texture2D, side: float, color := EpicUI.GOLD) -> EpicTile:
	var t := EpicTile.new()
	t.picture = pic
	t.tint = color
	t.flat = true
	t.custom_minimum_size = Vector2(side, side)
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		t.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	return t


func mark(text_: String, color: Color, is_chosen: bool) -> void:
	badge = text_
	badge_color = color
	chosen = is_chosen
	queue_redraw()


func _process(delta: float) -> void:
	var goal := 1.0 if chosen or is_hovered() or has_focus() else 0.0
	if _lift != goal:
		_lift = move_toward(_lift, goal, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var e := smoothstep(0.0, 1.0, _lift)
	var r := Rect2(Vector2.ZERO, size).grow(3.0 * e - 1.0)
	if e > 0.0:
		for i in 4:  # soft halo
			draw_rect(r.grow(2.0 + i * 2.5), Color(tint, 0.13 * e * (1.0 - i * 0.22)))
	draw_rect(r, Color(0.04, 0.025, 0.03, 0.95))
	if picture:
		var ps := picture.get_size()
		var side := minf(ps.x, ps.y)
		draw_texture_rect_region(picture, r.grow(-2), Rect2((ps.x - side) * 0.5, 0, side, side), Color(1, 1, 1).darkened(0.32 * (1.0 - e)))
	draw_rect(r, Color(EpicUI.GOLD, 0.35).lerp(Color(1.0, 0.90, 0.62), e) if badge.is_empty() else badge_color, false, 1.0 + 1.5 * maxf(e, float(not badge.is_empty())))
	if not badge.is_empty():
		var f := EpicUI.TITLE_FONT
		var h := 21.0
		var w := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0
		var at := Rect2(r.position, Vector2(w, h))
		draw_rect(at, badge_color)
		draw_string(f, at.position + Vector2(7, 16), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.08, 0.03, 0.02))
