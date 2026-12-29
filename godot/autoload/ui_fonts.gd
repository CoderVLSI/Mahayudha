extends Node
## Alegreya Sans everywhere, Cinzel for headings. Runs before any screen is built.

const HEADING_SIZE := 22

var _title: Font = preload("res://assets/fonts/font_title.ttf")
var _body: Font = preload("res://assets/fonts/font_body.ttf")
var _sanskrit: Font = preload("res://assets/fonts/font_sanskrit.ttf")


func _init() -> void:
	for f in [_body, _title]:  # Devanagari and the rarer marks of transliteration
		f.fallbacks = [_sanskrit]
	ThemeDB.fallback_font = _body


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if (n is Label or n is Button) and not n.has_theme_font_override("font") and n.has_theme_font_size_override("font_size") and n.get_theme_font_size("font_size") >= HEADING_SIZE:
		n.add_theme_font_override("font", _title)
