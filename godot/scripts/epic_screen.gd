class_name EpicScreen
extends Control
## Base of the screens behind the main menu. They all share one living battlefield, which is handed
## from screen to screen, so moving between them is a camera flight and not a load.

var stage: MenuStage
var ui: Control  # everything that fades in and out
var _leaving := false


## Call first. `mode` is one of MenuStage.MODES.
func open(mode: String, title: String) -> void:
	stage = MenuStage.claim(self, mode)
	get_tree().quit_on_go_back = false  # the phone's back key goes back one screen
	var touch := Control.new()  # empty space turns the hero
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			stage.turn += e.relative.x * 0.011
	)
	add_child(touch)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = ShaderMaterial.new()
	shade.material.shader = load("res://shaders/menu_shade.gdshader")
	if mode == "lobby":
		shade.material.set_shader_parameter("side", 0.12)
	ui.add_child(shade)
	var back := button("‹  BACK", back_pressed, false, Vector2(120, 46))
	place(back, Control.PRESET_TOP_LEFT, Vector2(40, 30))
	var t := EpicUI.gold(title, 44)
	place(t, Control.PRESET_TOP_LEFT, Vector2(184, 22))
	ui.modulate.a = 0.0
	create_tween().tween_property(ui, "modulate:a", 1.0, 0.45).set_delay(0.1)


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true


func place(c: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	ui.add_child(c)
	c.set_anchors_preset(preset)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if c.anchor_left == 1.0 else (Control.GROW_DIRECTION_BOTH if c.anchor_left == 0.5 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if c.anchor_top == 1.0 else (Control.GROW_DIRECTION_BOTH if c.anchor_top == 0.5 else Control.GROW_DIRECTION_END)
	c.offset_left = offset.x
	c.offset_right = offset.x
	c.offset_top = offset.y
	c.offset_bottom = offset.y


func button(s: String, action: Callable, primary := false, size_ := Vector2(200, 50)) -> Button:
	var b := EpicUI.button(s, primary, size_)
	b.pressed.connect(action)
	b.mouse_entered.connect(func() -> void: sfx("ui_hover"))
	return b


func sfx(id: String) -> void:
	get_node("/root/AudioManager").play_sfx(id)


func back_pressed() -> void:
	sfx("ui_click")
	go("main_menu")


func go(scene: String) -> void:
	if _leaving:
		return
	_leaving = true
	leave(self, stage, ui, scene)


## Fade the lettering out and hand the field on, or fade to black before a battle.
static func leave(screen: Control, field: MenuStage, lettering: CanvasItem, scene: String) -> void:
	var tree := screen.get_tree()
	var tw := screen.create_tween()
	if scene in ["arena", "mace_duel"]:
		var black := ColorRect.new()
		black.color = Color(0, 0, 0, 0)
		black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screen.add_child(black)
		tw.tween_property(black, "color:a", 1.0, 0.5)
	else:
		tw.tween_property(lettering, "modulate:a", 0.0, 0.2)
		tw.tween_callback(field.park)
	tw.tween_callback(func() -> void: tree.change_scene_to_file("res://scenes/%s.tscn" % scene))


func start_battle() -> void:
	sfx("ui_select")
	var gs := get_node("/root/GameState")
	gs.game_mode = "solo_ai"
	gs.set_player_character(gs.selected_player_char)  # names from an online duel do not stay
	gs.set_opponent_character(gs.selected_opponent_char)
	go("arena")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and ui:
		back_pressed()
