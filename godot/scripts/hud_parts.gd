class_name HudParts
extends RefCounted
## The drawn pieces of the battle screen, in the gold and dark glass of the menus.

const INK := Color(0.05, 0.03, 0.035)
const LINE := Color(1.0, 0.90, 0.62)
const LIFE := Color(0.30, 0.78, 0.46)
const FOE := Color(0.88, 0.24, 0.18)
const ENERGY := Color(0.40, 0.70, 0.98)


## A stripe that fades out to both sides.
static func band(c: CanvasItem, r: Rect2, color: Color) -> void:
	var clear := Color(color, 0.0)
	var mid := r.position.x + r.size.x * 0.5
	for half in [[r.position.x, clear, color], [mid, color, clear]]:
		var x: float = half[0]
		c.draw_polygon([Vector2(x, r.position.y), Vector2(x + r.size.x * 0.5, r.position.y), Vector2(x + r.size.x * 0.5, r.end.y), Vector2(x, r.end.y)], [half[1], half[2], half[2], half[1]])


static func diamond(c: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	c.draw_colored_polygon([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)], color)


## Slanted bar. A pale strip stays behind for a moment to show what the last blow took.
class Bar extends Control:
	var color := LIFE
	var mirrored := false
	var trail := true
	var max_value := 100.0
	var value := 100.0:
		set(v):
			if v < value:
				_wait = 0.45
			value = v
			queue_redraw()
	var _ghost := 1.0
	var _wait := 0.0
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func ratio() -> float:
		return clampf(value / maxf(max_value, 1.0), 0.0, 1.0)

	func _process(delta: float) -> void:
		var r := ratio()
		if _ghost < r:
			_ghost = r
		elif _ghost > r:
			_wait -= delta
			if _wait <= 0.0:
				_ghost = move_toward(_ghost, r, delta * 0.55)
				queue_redraw()
		if trail and r < 0.25 and r > 0.0:
			_t += delta
			queue_redraw()

	func _piece(a: float, b: float, y0: float, y1: float, top: Color, low: Color) -> void:
		if b - a < 0.002:
			return
		var s := size.y * 0.5  # slant
		var w := size.x - s
		var p: Array[Vector2] = []
		for q: Vector2 in [Vector2(a * w + s * (1.0 - y0), y0 * size.y), Vector2(b * w + s * (1.0 - y0), y0 * size.y), Vector2(b * w + s * (1.0 - y1), y1 * size.y), Vector2(a * w + s * (1.0 - y1), y1 * size.y)]:
			p.append(Vector2(size.x - q.x, q.y) if mirrored else q)
		draw_polygon(p, [top, top, low, low])

	func _draw() -> void:
		var r := ratio()
		var c := color
		if trail and r < 0.25:
			c = c.lerp(Color(1.0, 0.55, 0.35), 0.5 + 0.5 * sin(_t * 9.0))
		_piece(-0.012, 1.012, -0.13, 1.13, Color(INK, 0.9), Color(INK, 0.9))
		_piece(0, 1, 0, 1, Color(0.16, 0.10, 0.09, 0.85), Color(0.09, 0.05, 0.05, 0.85))
		if trail:
			_piece(r, _ghost, 0, 1, Color(1.0, 0.93, 0.72), Color(1.0, 0.80, 0.45))
		_piece(0, r, 0, 1, c.lightened(0.22), c.darkened(0.38))
		_piece(0, r, 0.08, 0.42, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.04))
		_piece(0, 1, 1.0, 1.0 + 1.6 / size.y, Color(EpicUI.GOLD, 0.85), Color(EpicUI.GOLD, 0.85))


class Portrait extends Control:
	var ring := EpicUI.GOLD
	var portrait_tex: Texture2D = null:
		set(t):
			portrait_tex = t
			queue_redraw()

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 5.0
		draw_circle(c, r + 5.0, Color(INK, 0.75))
		draw_circle(c, r, INK)
		if portrait_tex:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var v := Vector2.from_angle(TAU * i / 48.0)
				pts.append(c + v * (r - 2.0))
				uvs.append(Vector2(0.5, 0.38) + v * 0.32)
			draw_colored_polygon(pts, Color.WHITE, uvs, portrait_tex)
		draw_arc(c, r, 0, TAU, 64, EpicUI.GOLD.darkened(0.25), 4.0, true)
		draw_arc(c, r + 0.8, PI * 1.02, PI * 1.72, 32, LINE, 2.4, true)
		draw_arc(c, r - 4.0, 0, TAU, 64, Color(ring, 0.9), 1.6, true)
		for i in 4:
			HudParts.diamond(self, c + Vector2.from_angle(PI * 0.5 * i) * r, 4.5, LINE)


## Fading stripe with gold lines: behind the clock, the astra's name and the result.
class Ribbon extends Control:
	var accent := EpicUI.GOLD:
		set(v):
			accent = v
			queue_redraw()
	var strength := 0.72

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		HudParts.band(self, Rect2(Vector2.ZERO, size), Color(INK, strength))
		for y: float in [0.0, size.y - 1.5]:
			HudParts.band(self, Rect2(size.x * 0.08, y, size.x * 0.84, 1.5), accent)
		HudParts.diamond(self, Vector2(size.x * 0.5, size.y - 0.75), 4.5, accent.lightened(0.3))


## One carried astra: picture, place, price, and the wait until it can be used again.
class AstraSlot extends Button:
	var picture: Texture2D
	var key := ""
	var cost := 0
	var tint := EpicUI.GOLD
	var affordable := true
	var ratio := 0.0
	var wait_text := ""
	var disc := false:  # round on phones, like the other thumb buttons
		set(v):
			disc = v
			queue_redraw()
	var held := false:
		set(v):
			held = v
			create_tween().tween_property(self, "scale", Vector2.ONE * (1.14 if v else 1.0), 0.08)
			queue_redraw()
	var _flash := 0.0
	var _refused := 0.0

	func _init() -> void:
		focus_mode = FOCUS_NONE
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= size.x * 0.5 + 5.0 if disc else Rect2(Vector2.ZERO, size).has_point(p)

	func refuse() -> void:
		_refused = 1.0

	func set_wait(remaining: float, total: float) -> void:
		var was := ratio
		ratio = clampf(remaining / total, 0.0, 1.0) if remaining > 0.05 and total > 0.0 else 0.0
		wait_text = "" if ratio == 0.0 else ("%.1f" % remaining if remaining < 2.0 else str(int(ceil(remaining))))
		if was > 0.0 and ratio == 0.0:
			_flash = 1.0
		if was > 0.0 or ratio > 0.0:
			queue_redraw()

	func set_affordable(on: bool) -> void:
		if on != affordable:
			affordable = on
			queue_redraw()

	func _process(delta: float) -> void:
		if _flash > 0.0:
			_flash = maxf(0.0, _flash - delta * 2.2)
			queue_redraw()
		if _refused > 0.0:
			_refused = maxf(0.0, _refused - delta * 3.2)
			queue_redraw()

	func _draw() -> void:
		if _refused > 0.0:
			draw_set_transform(Vector2(sin(_refused * 26.0) * 7.0 * _refused, 0))
		if disc:
			_draw_disc()
			return
		var r := Rect2(Vector2.ZERO, size)
		var ready := affordable and ratio == 0.0
		draw_rect(r.grow(2), Color(INK, 0.9))
		if picture:
			draw_texture_rect(picture, r, false, Color.WHITE if ready else Color(0.48, 0.46, 0.46))
		if ratio > 0.0:
			var c := r.get_center()
			var pts := PackedVector2Array([c])
			for i in 33:
				var v := Vector2.from_angle(-PI * 0.5 - TAU * ratio * (1.0 - i / 32.0))
				pts.append(c + v / maxf(absf(v.x), absf(v.y)) * size * 0.5)
			draw_colored_polygon(pts, Color(INK, 0.78))
		draw_rect(r, Color(tint.lerp(LINE, 0.55), 1.0) if ready else Color(EpicUI.GOLD, 0.38), false, 2.0)
		if _flash > 0.0:
			for i in 4:
				draw_rect(r.grow(2.0 + i * 3.0 * (1.0 - _flash)), Color(LINE, _flash * 0.6), false, 2.0)
			draw_rect(r, Color(1, 1, 1, _flash * 0.35))
		var f := EpicUI.TITLE_FONT
		if not key.is_empty():
			draw_rect(Rect2(0, 0, 18, 18), EpicUI.GOLD if ready else Color(0.55, 0.45, 0.32))
			draw_string(f, Vector2(0, 14), key, HORIZONTAL_ALIGNMENT_CENTER, 18, 13, INK)
		if not wait_text.is_empty():
			_centred(f, wait_text, size.y * 0.5 + 9.0, 25, Color.WHITE)
		elif cost > 0:
			draw_string_outline(ThemeDB.fallback_font, Vector2(0, size.y - 5), str(cost), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5, 15, 5, INK)
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y - 5), str(cost), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5, 15, ENERGY.lightened(0.35) if affordable else Color(1.0, 0.45, 0.35))

	func _draw_disc() -> void:
		var c := size * 0.5
		var r := c.x - 3.0
		var ready := affordable and ratio == 0.0
		draw_circle(c, r + 3.0, Color(0, 0, 0, 0.35))
		draw_circle(c, r, Color(INK, 0.9))
		if picture:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 40:
				var v := Vector2.from_angle(TAU * i / 40.0)
				pts.append(c + v * (r - 3.0))
				uvs.append(Vector2(0.5, 0.5) + v * 0.47)
			draw_colored_polygon(pts, Color.WHITE if ready else Color(0.48, 0.46, 0.46), uvs, picture)
		if ratio > 0.0:
			var pie := PackedVector2Array([c])
			for i in 41:
				pie.append(c + Vector2.from_angle(-PI * 0.5 - TAU * ratio * (1.0 - i / 40.0)) * (r - 3.0))
			draw_colored_polygon(pie, Color(INK, 0.78))
		var edge := FOE.lightened(0.2) if _refused > 0.0 else (Color(tint.lerp(LINE, 0.55), 1.0) if ready else Color(EpicUI.GOLD, 0.38))
		draw_arc(c, r, 0, TAU, 56, edge, 4.5 if held else 2.6, true)
		if held:
			draw_arc(c, r + 6.0, 0, TAU, 56, Color(tint.lightened(0.35), 0.8), 3.0, true)
		if _flash > 0.0:
			draw_arc(c, r + 14.0 * (1.0 - _flash), 0, TAU, 56, Color(LINE, _flash), 4.0, true)
			draw_circle(c, r, Color(1, 1, 1, _flash * 0.35))
		if not wait_text.is_empty():
			_centred(EpicUI.TITLE_FONT, wait_text, c.y + 10.0, 28, Color.WHITE)
		elif cost > 0:
			var at := Vector2(c.x, size.y - 8.0)
			draw_circle(at, 13.0, Color(INK, 0.92))
			draw_arc(at, 13.0, 0, TAU, 28, edge, 1.5, true)
			draw_string(ThemeDB.fallback_font, at + Vector2(-13, 5), str(cost), HORIZONTAL_ALIGNMENT_CENTER, 26, 14, ENERGY.lightened(0.35) if affordable else Color(1.0, 0.45, 0.35))

	func _centred(f: Font, s: String, y: float, px: int, color: Color) -> void:
		draw_string_outline(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 7, INK)
		draw_string(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)


## The arrows left in the quiver, one mark each.
class Arrows extends Control:
	const STEP := 13.0
	var left := 12
	var most := 12

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func set_count(n: int, m: int) -> void:
		if n == left and m == most:
			return
		left = n
		most = m
		custom_minimum_size.x = STEP * m + 34.0
		queue_redraw()

	func _draw() -> void:
		var low := left <= 3
		var f := EpicUI.TITLE_FONT
		var x0 := size.x - STEP * most
		HudParts.band(self, Rect2(-20, -3, size.x + 40, size.y + 6), Color(INK, 0.55))
		draw_string_outline(f, Vector2(x0 - 36, size.y - 5), str(left), HORIZONTAL_ALIGNMENT_RIGHT, 30, 19, 5, INK)
		draw_string(f, Vector2(x0 - 36, size.y - 5), str(left), HORIZONTAL_ALIGNMENT_RIGHT, 30, 19, FOE.lightened(0.25) if low else LINE)
		for i in most:
			var x := x0 + STEP * (i + 0.5)
			var on := i < left
			var c := Color(LINE if not low else FOE.lightened(0.25), 1.0) if on else Color(EpicUI.MUTED, 0.28)
			draw_line(Vector2(x, 5), Vector2(x, size.y - 2), c, 1.8, true)
			draw_colored_polygon([Vector2(x, 0), Vector2(x + 3.4, 7), Vector2(x - 3.4, 7)], c)
			if on:
				for k in 2:
					var y := size.y - 7.0 + k * 3.5
					draw_polyline([Vector2(x - 3.4, y + 2.6), Vector2(x, y), Vector2(x + 3.4, y + 2.6)], Color(0.86, 0.26, 0.18), 1.6, true)


## Round button made like the joystick: a glass dish with gold rings and a knob carrying the sign.
class RoundButton extends Button:
	var sign_id := ""
	var caption := ""
	var key := ""
	var tint := EpicUI.GOLD
	var picture: Texture2D
	var charge := 0.0:  # golden ring, 0 to 1
		set(v):
			if absf(v - charge) > 0.003 or (v >= 1.0) != (charge >= 1.0) or (v == 0.0 and charge != 0.0):
				charge = v
				queue_redraw()
	var held := false:
		set(v):
			held = v
			if not v:
				_knob = Vector2.ZERO
			queue_redraw()
	var _knob := Vector2.ZERO

	static func make(sign_: String, caption_: String, diameter: float, tint_: Color) -> RoundButton:
		var b := RoundButton.new()
		b.sign_id = sign_
		b.caption = caption_
		b.tint = tint_
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(diameter, diameter)
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.button_down.connect(func() -> void: b.held = true)
		b.button_up.connect(func() -> void: b.held = false)
		return b

	## The knob follows the thumb that aims.
	func slide(by: Vector2) -> void:
		_knob = (_knob + by * 0.35).limit_length(size.x * 0.13)
		queue_redraw()

	## Only the disc answers, so neighbours can stand close.
	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= size.x * 0.5 + 4.0

	func _draw() -> void:
		var c := size * 0.5
		var r := c.x - 3.0
		var knob := r * 0.76
		var glow := tint.lerp(LINE, 0.35)
		draw_circle(c, r + 3.0, Color(0, 0, 0, 0.30))
		draw_circle(c, r, Color(INK, 0.62))
		draw_arc(c, r, 0, TAU, 64, Color(EpicUI.GOLD, 0.9), 2.5, true)
		if charge > 0.01:
			draw_arc(c, r - 1.0, -PI * 0.5, -PI * 0.5 + TAU * minf(charge, 1.0), 64, LINE, 5.5, true)
		var k := c + _knob
		draw_circle(k + Vector2(0, 2), knob + 1.0, Color(0, 0, 0, 0.45))
		draw_circle(k, knob, Color(tint.darkened(0.52), 0.96) if held else Color(tint.darkened(0.80), 0.90))
		draw_arc(k, knob, 0, TAU, 64, Color(glow, 1.0 if held else 0.75), 2.2, true)
		draw_arc(k, knob - 4.0, PI * 1.1, PI * 1.9, 32, Color(1, 1, 1, 0.20), 2.0, true)
		var ink := Color.WHITE if held else Color(1.0, 0.93, 0.76)
		var has_text := not caption.is_empty()
		var at := k - Vector2(0, knob * (0.17 if has_text else 0.0))
		if picture:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 40:
				var v := Vector2.from_angle(TAU * i / 40.0)
				pts.append(k + v * (knob - 1.5))
				uvs.append(Vector2(0.5, 0.48) + v * 0.40)
			draw_colored_polygon(pts, Color.WHITE, uvs, picture)
		else:
			Signs.draw(self, sign_id, at, knob * (0.52 if has_text else 0.62), ink, glow)
		if has_text:
			var px := int(clampf(size.x * 0.135, 11.0, 15.0))
			draw_string_outline(EpicUI.TITLE_FONT, Vector2(k.x - r, k.y + knob * 0.70), caption, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, 4, INK)
			draw_string(EpicUI.TITLE_FONT, Vector2(k.x - r, k.y + knob * 0.70), caption, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, ink)
		if not key.is_empty():
			draw_circle(Vector2(c.x, size.y - 5), 11, EpicUI.GOLD)
			draw_string(EpicUI.TITLE_FONT, Vector2(c.x - 11, size.y), key, HORIZONTAL_ALIGNMENT_CENTER, 22, 14, INK)


## Signs on the round buttons, drawn so they stay sharp at any size. Points run from -1 to 1.
class Signs:
	const LIMBS := {
		"jump": [[0.12, -0.42, -0.08, 0.10], [0.10, -0.36, 0.46, -0.48, 0.66, -0.86], [0.10, -0.36, -0.32, -0.26, -0.56, -0.58], [-0.08, 0.10, 0.42, 0.14, 0.34, 0.60], [-0.08, 0.10, -0.42, 0.42, -0.86, 0.32]],
		"dodge": [[0.36, -0.34, -0.06, 0.14], [0.32, -0.26, 0.62, 0.04, 0.92, -0.10], [0.32, -0.26, -0.10, -0.32, -0.34, -0.04], [-0.06, 0.14, 0.42, 0.30, 0.36, 0.84], [-0.06, 0.14, -0.40, 0.52, -0.92, 0.66]],
	}
	const HEADS := {"jump": Vector2(0.24, -0.72), "dodge": Vector2(0.54, -0.62)}
	const TRACES := {"jump": [[-0.30, 0.78, -0.30, 1.0], [0.0, 0.70, 0.0, 1.0], [0.30, 0.78, 0.30, 1.0]], "dodge": [[-1.0, -0.42, -0.42, -0.42], [-1.05, -0.10, -0.62, -0.10], [-1.0, 0.22, -0.55, 0.22]]}

	static func line(c: CanvasItem, at: Vector2, s: float, p: Array, color: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for i in p.size() / 2:
			pts.append(at + Vector2(p[i * 2], p[i * 2 + 1]) * s)
		c.draw_polyline(pts, color, w * s, true)
		for q in pts:
			c.draw_circle(q, w * s * 0.5, color)

	static func draw(c: CanvasItem, id: String, at: Vector2, s: float, ink: Color, glow: Color) -> void:
		match id:
			"jump", "dodge":
				for t in TRACES[id]:
					line(c, at, s, t, glow, 0.10)
				for l in LIMBS[id]:
					line(c, at, s, l, ink, 0.20)
				c.draw_circle(at + HEADS[id] * s, s * 0.19, ink)
			"bow":
				# A drawn bow, its arrow pointing up and to the right.
				var x := Vector2.from_angle(-PI * 0.25) * s
				var y := x.orthogonal()
				var limb := PackedVector2Array()
				for i in 17:
					var u := i / 8.0 - 1.0
					limb.append(at + x * (0.42 - 0.62 * u * u + 0.10 * pow(absf(u), 6.0)) + y * u * 1.02)
				c.draw_polyline(limb, ink, s * 0.17, true)
				c.draw_polyline([limb[0], at - x * 0.72, limb[16]], Color(ink, 0.75), s * 0.05, true)
				c.draw_line(at - x * 0.72, at + x * 0.95, glow, s * 0.10, true)
				c.draw_colored_polygon([at + x * 1.25, at + x * 0.82 + y * 0.20, at + x * 0.82 - y * 0.20], glow)
				for k in 2:
					var b := at - x * (0.72 - k * 0.16)
					c.draw_polyline([b - x * 0.16 + y * 0.18, b, b - x * 0.16 - y * 0.18], glow, s * 0.07, true)
			"mace", "heavy":
				var x := Vector2.from_angle(-PI * 0.25) * s
				var y := x.orthogonal()
				var head := at + x * 0.42
				c.draw_line(at - x * 1.05, head, ink, s * 0.17, true)
				c.draw_line(at - x * 0.66 - y * 0.18, at - x * 0.66 + y * 0.18, glow, s * 0.10, true)
				c.draw_circle(head, s * 0.44, ink)
				c.draw_arc(head, s * 0.44, 0, TAU, 32, glow, s * 0.07, true)
				for k in [-0.5, 0.0, 0.5]:
					c.draw_line(head - x * 0.36 + y * k * 0.5, head + x * 0.36 + y * k * 0.5, INK, s * 0.06, true)
				c.draw_colored_polygon([head + x * 0.72, head + x * 0.42 + y * 0.13, head + x * 0.42 - y * 0.13], ink)
				if id == "heavy":
					for k in 5:
						var v := Vector2.from_angle(-PI * 0.25 + (k - 2) * 0.62) * s
						c.draw_line(head + v * 0.66, head + v * 0.92, glow, s * 0.10, true)
			"block":
				var edge := PackedVector2Array()
				for q: Vector2 in [Vector2(0, -0.98), Vector2(0.42, -0.78), Vector2(0.84, -0.72), Vector2(0.80, 0.02), Vector2(0.50, 0.58), Vector2(0, 0.98), Vector2(-0.50, 0.58), Vector2(-0.80, 0.02), Vector2(-0.84, -0.72), Vector2(-0.42, -0.78), Vector2(0, -0.98)]:
					edge.append(at + q * s)
				c.draw_colored_polygon(edge.slice(0, 10), Color(glow, 0.35))
				c.draw_polyline(edge, ink, s * 0.14, true)
				c.draw_circle(at - Vector2(0, 0.08) * s, s * 0.26, ink)
				c.draw_arc(at - Vector2(0, 0.08) * s, s * 0.42, 0, TAU, 32, ink, s * 0.06, true)
			"quake":
				line(c, at, s, [-1.0, 0.12, -0.52, 0.02, -0.26, 0.20, 0.0, 0.0, 0.28, 0.20, 0.52, 0.02, 1.0, 0.12], ink, 0.15)
				line(c, at, s, [0.0, 0.02, -0.14, 0.42, 0.12, 0.60, 0.0, 1.0], ink, 0.13)
				for l in [[0.0, -0.95, 0.0, -0.28], [-0.62, -0.72, -0.36, -0.20], [0.62, -0.72, 0.36, -0.20]]:
					line(c, at, s, l, glow, 0.12)
			"vajra":
				var gem := [Vector2(-0.55, -0.70), Vector2(0.55, -0.70), Vector2(0.98, -0.18), Vector2(0, 0.95), Vector2(-0.98, -0.18)]
				var pts := PackedVector2Array()
				for q: Vector2 in gem:
					pts.append(at + q * s)
				c.draw_colored_polygon(pts, Color(glow, 0.45))
				pts.append(pts[0])
				c.draw_polyline(pts, ink, s * 0.12, true)
				line(c, at, s, [-0.98, -0.18, 0.98, -0.18], ink, 0.08)
				line(c, at, s, [-0.40, -0.18, 0.0, 0.95, 0.40, -0.18, 0.0, -0.70, -0.40, -0.18], ink, 0.08)
			"cancel":
				line(c, at, s, [-0.6, -0.6, 0.6, 0.6], ink, 0.24)
				line(c, at, s, [0.6, -0.6, -0.6, 0.6], ink, 0.24)
			"pause":
				for k in [-0.36, 0.36]:
					line(c, at, s, [k, -0.62, k, 0.62], ink, 0.30)
