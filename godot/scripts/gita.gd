extends EpicScreen
## The Bhagavad Gita, complete: 18 chapters, 700 verses, in Sanskrit with four ways to read each.

const WAYS := ["PLAIN ENGLISH", "ANNIE BESANT", "हिन्दी", "WORD BY WORD"]

var _rows := {}
var _list: ScrollContainer
var _heading: Label
var _by: Label
var _sanskrit: Label
var _iast: Label
var _meaning: Label
var _scroll: ScrollContainer
var _words: GridContainer
var _tabs: Array[Button] = []
var _where: Label
var _slide: HSlider
var _from := Vector2.INF
@onready var _g := get_node("/root/Campaign")


func _ready() -> void:
	open("gita", "BHAGAVAD GITA")
	stage.show_foe(false)
	if stage.archer:
		stage.archer.visible = false
	var veil := ColorRect.new()  # quiet behind the words
	veil.color = Color(0.03, 0.015, 0.02, 0.50)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(veil)
	ui.move_child(veil, 1)

	_list = ScrollContainer.new()
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui.add_child(_list)
	_list.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_list.offset_left = 40
	_list.offset_right = 356
	_list.offset_top = 96
	_list.offset_bottom = -28
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	_list.add_child(col)
	for c in range(1, 19):
		var b := button("", _open_chapter.bind(c), false, Vector2(300, 58))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", 17)
		_rows[c] = b
		col.add_child(b)

	var page := EpicUI.glass(Vector2(30, 12))
	ui.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = 376
	page.offset_right = -40
	page.offset_top = 96
	page.offset_bottom = -28
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	page.add_child(v)
	_heading = EpicUI.text("", 24, EpicUI.GOLD, true)
	_by = EpicUI.text("", 17, EpicUI.MUTED)
	_sanskrit = EpicUI.text("", 29, Color(1.0, 0.91, 0.70))
	_iast = EpicUI.text("", 18, EpicUI.MUTED)
	for l: Label in [_heading, _by, _sanskrit, _iast]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	v.add_child(EpicUI.gap(2))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	for i in WAYS.size():
		var b := button(WAYS[i], _read_as.bind(i), false, Vector2(168, 40))
		_tabs.append(b)
		tabs.add_child(b)
	v.add_child(tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll.add_child(inner)
	_meaning = EpicUI.text("", 24)
	_meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meaning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(_meaning)
	_words = GridContainer.new()
	_words.columns = 2
	_words.add_theme_constant_override("h_separation", 34)
	_words.add_theme_constant_override("v_separation", 6)
	inner.add_child(_words)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	var back := button("‹", _step.bind(-1), false, Vector2(84, 50))
	back.name = "Back"
	back.add_theme_font_size_override("font_size", 34)
	foot.add_child(back)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 0)
	_where = EpicUI.text("", 17)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slide = HSlider.new()
	_slide.custom_minimum_size.y = 26
	_slide.min_value = 1
	_slide.step = 1
	_slide.value_changed.connect(func(x: float) -> void: _show(_g.chapter, int(x)))
	mid.add_child(_where)
	mid.add_child(_slide)
	foot.add_child(mid)
	var on := button("›", _step.bind(1), true, Vector2(84, 50))
	on.name = "On"
	on.add_theme_font_size_override("font_size", 34)
	foot.add_child(on)
	v.add_child(foot)
	var credit := EpicUI.text("Meanings: Bhagavad Gita verse data from readgita.com (https://readgita.com), CC BY 4.0. Besant: 1922.", 12, Color(EpicUI.MUTED, 0.75))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(credit)
	_show(_g.chapter, _g.verse)
	await get_tree().process_frame
	_list.ensure_control_visible(_rows[_g.chapter])


func _open_chapter(c: int) -> void:
	sfx("ui_click")
	_show(c, 1)


func _step(by: int) -> void:
	var c: int = _g.chapter
	var v: int = _g.verse + by
	if v < 1:
		if c == 1:
			return
		c -= 1
		v = _g.CHAPTERS[c - 1]
	elif v > _g.CHAPTERS[c - 1]:
		if c == 18:
			return
		c += 1
		v = 1
	sfx("ui_hover")
	_show(c, v)


func _read_as(i: int) -> void:
	sfx("ui_click")
	_g.reading = i
	_show(_g.chapter, _g.verse)


func _show(c: int, v: int) -> void:
	_g.open_verse(c, v)
	var ch: Dictionary = _g.gita(c)
	var x: Dictionary = ch["verses"][v - 1]
	_heading.text = "Chapter %d   ·   %s" % [c, ch["en"]]
	_by.text = "%s   ·   %s" % [ch["name"], x["by"]]
	_sanskrit.text = "\n".join(x["sa"])
	_sanskrit.add_theme_font_size_override("font_size", 23 if x["sa"].size() > 2 else 29)
	_iast.text = "\n".join(x["ia"])
	_iast.add_theme_font_size_override("font_size", 15 if x["sa"].size() > 2 else 18)
	_meaning.visible = _g.reading < 3
	_words.visible = _g.reading == 3
	for n in _words.get_children():
		n.free()
	if _g.reading < 3:
		_meaning.text = x[["en", "be", "hi"][_g.reading]]
	else:
		for w: Array in x["w"]:
			var a := EpicUI.text("%s   %s" % [w[0], w[1]], 18, Color(1.0, 0.88, 0.64))
			a.custom_minimum_size.x = 330
			var b := EpicUI.text(w[2], 18)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.x = 360
			_words.add_child(a)
			_words.add_child(b)
	_scroll.scroll_vertical = 0
	_where.text = "Verse %d.%d   ·   %d of 700 read" % [c, v, _g.read_total()]
	_slide.set_block_signals(true)
	_slide.max_value = _g.CHAPTERS[c - 1]
	_slide.value = v
	_slide.set_block_signals(false)
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", EpicUI.GOLD if i == _g.reading else Color(EpicUI.IVORY, 0.6))
	for i: int in _rows:
		_rows[i].text = "%d   %s\n      %d of %d read" % [i, _g.gita(i)["en"], _g.read_in(i), _g.CHAPTERS[i - 1]]
		_rows[i].add_theme_color_override("font_color", EpicUI.GOLD if i == c else Color(EpicUI.IVORY, 0.75))


## Turn the page with a finger.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var on_page: bool = event.position.x > 380.0 and not _slide.get_global_rect().grow(14).has_point(event.position)
			_from = event.position if on_page else Vector2.INF
		elif _from != Vector2.INF:
			var d: Vector2 = event.position - _from
			_from = Vector2.INF
			if absf(d.x) > 90.0 and absf(d.x) > absf(d.y) * 2.0:
				_step(-1 if d.x > 0.0 else 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_page_down"):
		_step(1)
	elif event.is_action_pressed("ui_page_up"):
		_step(-1)
	else:
		super(event)


func back_pressed() -> void:
	sfx("ui_click")
	if stage.archer:
		stage.archer.visible = true
	go(_g.back_to)
