class_name Lips
extends RefCounted
## What the mouth does at each moment of each recorded voice (tools/audio/lips.py).

const FPS := 25.0
static var _table := {}


## x: how far open (0..1), y: rounded (-1) to drawn wide (1). Nothing known of this voice: a rhythm like speech.
static func at(voice: String, seconds: float) -> Vector2:
	if _table.is_empty():
		_table = (load("res://assets/audio/lips.json") as JSON).data
	if not _table.has(voice):
		return babble(seconds)
	var s: String = _table[voice]
	var k := maxf(seconds, 0.0) * FPS
	var i := int(k)
	return _pair(s, i).lerp(_pair(s, i + 1), k - i)


static func _pair(s: String, i: int) -> Vector2:
	if i * 2 + 1 >= s.length():
		return Vector2.ZERO
	return Vector2((s.unicode_at(i * 2) - 65) / 25.0, (s.unicode_at(i * 2 + 1) - 65) / 12.5 - 1.0)


static func babble(t: float) -> Vector2:
	var o := 0.5 + 0.5 * sin(t * 21.0 + 1.7 * sin(t * 5.1))
	return Vector2(o * (0.45 + 0.35 * sin(t * 3.7)) * smoothstep(-0.9, -0.5, sin(t * 1.9)), sin(t * 7.3))
