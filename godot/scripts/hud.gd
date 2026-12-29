extends Control

## Battle screen of both kinds of duel. The drawn pieces are in hud_parts.gd, the menu look in epic_ui.gd.
##   Top left and right: portrait, name, life and energy.  Top middle: clock and pause.
##   Bottom right: the five astras, arrows and reload; on phones all of it fans out around the fire button.
##   Bottom left on phones: joystick.  mace_duel.gd swaps the archery controls with set_melee_mode().

signal astra_button_down(slot_index: int)
signal astra_button_up(cancelled: bool)
signal reload_pressed()
signal fire_pressed()
signal fire_released()
signal move_input_changed(dir: Vector2)
signal dodge_pressed()
signal jump_pressed()
signal aim_dragged(delta_x: float)
signal aim_dragged_2d(delta: Vector2)
signal rematch_requested()
signal menu_requested()
signal pause_pressed()
signal touch_detected()

const GOLD_BRIGHT := EpicUI.GOLD

const QUIVER_ICON_PATH := "res://assets/icons/icon_quiver.png"
const SAFE_PAD_X := 22.0
const SAFE_PAD_Y := 14.0
const FIRE_AT := Vector2(116, 122)  # its centre, from the bottom right corner

# ---------------------------------------------------------------------------
# Custom vector widgets (crisp at any mobile DPI / expand aspect ratio)
# ---------------------------------------------------------------------------

class _VirtualJoystick extends Control:
	signal vector_changed(dir: Vector2)

	const BASE_RADIUS := 70.0
	const KNOB_RADIUS := 28.0
	const DEADZONE := 0.12

	var _touch_index: int = -1
	var _mouse_active: bool = false
	var _knob_offset: Vector2 = Vector2.ZERO
	var _last_emitted: Vector2 = Vector2.ZERO

	func _ready() -> void:
		custom_minimum_size = Vector2(152, 152)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var center := size * 0.5
		var base_r := minf(BASE_RADIUS, minf(size.x, size.y) * 0.46)

		# Outer obsidian translucent disc
		draw_circle(center, base_r + 3.0, Color(0, 0, 0, 0.30))
		draw_circle(center, base_r, Color(HudParts.INK, 0.62))
		# Hammered gold outer rings
		draw_arc(center, base_r, 0.0, TAU, 48, Color(0.847, 0.663, 0.267, 0.90), 3.0, true)
		draw_arc(center, base_r - 7.0, 0.0, TAU, 48, Color(0.965, 0.835, 0.482, 0.30), 1.2, true)
		# Subtle directional compass ticks
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var p0: Vector2 = center + d * (base_r - 16.0)
			var p1: Vector2 = center + d * (base_r - 5.0)
			draw_line(p0, p1, Color(0.965, 0.835, 0.482, 0.55), 2.0, true)

		# Inner draggable gold-rimmed thumb knob
		var knob_pos := center + _knob_offset
		var is_active := (_touch_index != -1 or _mouse_active)
		draw_circle(knob_pos + Vector2(0, 2), KNOB_RADIUS + 1.0, Color(0.0, 0.0, 0.0, 0.45))
		draw_circle(
			knob_pos,
			KNOB_RADIUS,
			Color(0.42, 0.26, 0.09, 0.96) if is_active else Color(0.17, 0.11, 0.06, 0.92)
		)
		draw_arc(
			knob_pos,
			KNOB_RADIUS,
			0.0,
			TAU,
			36,
			Color(0.965, 0.835, 0.482, 1.0) if is_active else Color(0.847, 0.663, 0.267, 0.88),
			2.6,
			true
		)
		draw_circle(knob_pos, 7.0, Color(0.965, 0.835, 0.482, 0.72 if is_active else 0.45))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed and _touch_index == -1:
				_touch_index = te.index
				_update_from_local(te.position)
				accept_event()
			elif not te.pressed and te.index == _touch_index:
				_reset()
				accept_event()
		elif event is InputEventScreenDrag:
			var de := event as InputEventScreenDrag
			if de.index == _touch_index:
				_update_from_local(de.position)
				accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_mouse_active = true
					_update_from_local(mb.position)
					accept_event()
				elif _mouse_active:
					_reset()
					accept_event()
		elif event is InputEventMouseMotion and _mouse_active:
			_update_from_local((event as InputEventMouseMotion).position)
			accept_event()

	func _update_from_local(local_pos: Vector2) -> void:
		var center := size * 0.5
		var max_dist := maxf(BASE_RADIUS - 14.0, 20.0)
		var delta := local_pos - center
		if delta.length() > max_dist:
			delta = delta.normalized() * max_dist
		_knob_offset = delta
		var raw := delta / max_dist
		var out_vec := Vector2.ZERO
		if raw.length() >= DEADZONE:
			out_vec = raw
		_emit_if_needed(out_vec)
		queue_redraw()

	func _reset() -> void:
		_touch_index = -1
		_mouse_active = false
		_knob_offset = Vector2.ZERO
		_emit_if_needed(Vector2.ZERO)
		queue_redraw()

	func _emit_if_needed(v: Vector2) -> void:
		if v.distance_to(_last_emitted) > 0.004 or (v == Vector2.ZERO and _last_emitted != Vector2.ZERO):
			_last_emitted = v
			vector_changed.emit(v)


class _ArcheryReticle extends Control:
	var target_draw_ratio: float = 0.0
	var smooth_draw_ratio: float = 0.0
	var is_locked_on: bool = false
	var astra_tint: Color = Color(0.95, 0.78, 0.32, 1.0)
	var hit_flash_time: float = 0.0
	var hit_flash_duration: float = 0.18
	var hit_is_crit: bool = false
	var perfect: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(120, 120)

	func trigger_hit(is_crit: bool = false) -> void:
		hit_is_crit = is_crit
		hit_flash_duration = 0.22 if is_crit else 0.18
		hit_flash_time = hit_flash_duration
		queue_redraw()

	func _process(delta: float) -> void:
		var dirty := false
		var new_smooth := lerpf(smooth_draw_ratio, clampf(target_draw_ratio, 0.0, 1.0), clampf(delta * 16.0, 0.0, 1.0))
		if absf(new_smooth - smooth_draw_ratio) > 0.002:
			smooth_draw_ratio = new_smooth
			dirty = true
		if hit_flash_time > 0.0:
			hit_flash_time = maxf(hit_flash_time - delta, 0.0)
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var d := clampf(smooth_draw_ratio, 0.0, 1.0)

		# Smoothly tighten outer ring & cardinal tick gap as the bow draws (0 -> 1)
		var outer_r := lerpf(27.0, 14.0, d)
		var tick_in := lerpf(15.0, 6.0, d)
		var tick_out := lerpf(25.0, 12.5, d)
		var tick_w := lerpf(1.8, 2.5, d)

		# Pick color: crimson-gold on target lock, otherwise glowing gold / Astra tint
		var base_col: Color = astra_tint.lerp(Color(1.0, 0.90, 0.52, 1.0), d * 0.6)
		var active_col: Color = Color(1.0, 0.30, 0.24, 0.98) if is_locked_on else base_col
		var shadow_col := Color(0.02, 0.02, 0.04, 0.72)

		# Subtle dark-gold thin outer ring (with contrast shadow outline for bright skies)
		draw_arc(center, outer_r, 0.0, TAU, 48, shadow_col, 3.0, true)
		draw_arc(center, outer_r, 0.0, TAU, 48, Color(active_col.r, active_col.g, active_col.b, lerpf(0.55, 0.96, d)), 1.4, true)

		# Full-draw golden charge halo arc when drawing
		if d > 0.03:
			draw_arc(center, outer_r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * d, 36, Color(active_col.r, active_col.g, active_col.b, 0.85), 2.0, true)

		# Release now for a guaranteed critical.
		if perfect:
			draw_arc(center, outer_r + 9.0, 0.0, TAU, 48, Color(1.0, 0.97, 0.78, 0.95), 3.0, true)

		# 4 crisp cardinal archery ticks
		var dirs: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		for dir in dirs:
			var p0 := center + dir * tick_in
			var p1 := center + dir * tick_out
			draw_line(p0, p1, shadow_col, tick_w + 1.8, true)
			draw_line(p0, p1, active_col, tick_w, true)

		# Tiny center dot (shifts to bright crimson-gold when locked on)
		var dot_r := lerpf(2.2, 3.0, d)
		draw_circle(center, dot_r + 1.1, shadow_col)
		draw_circle(center, dot_r, Color(1.0, 0.92, 0.58, 1.0) if not is_locked_on else Color(1.0, 0.36, 0.26, 1.0))

		# Hit-confirm diagonal X-flash
		if hit_flash_time > 0.0:
			var f := clampf(hit_flash_time / maxf(hit_flash_duration, 0.01), 0.0, 1.0)
			var x_in := lerpf(5.0, 7.0, 1.0 - f)
			var x_out := lerpf(15.0, 22.0 if hit_is_crit else 17.0, 1.0 - f)
			var x_col := Color(1.0, 0.44, 0.26, f) if hit_is_crit else Color(1.0, 0.95, 0.72, f)
			var x_w := 3.4 if hit_is_crit else 2.6
			for ang in [PI * 0.25, PI * 0.75, -PI * 0.25, -PI * 0.75]:
				var v := Vector2(cos(ang), sin(ang))
				draw_line(center + v * x_in, center + v * x_out, Color(0.0, 0.0, 0.0, f * 0.6), x_w + 1.6, true)
				draw_line(center + v * x_in, center + v * x_out, x_col, x_w, true)


# {root, portrait, name, life, energy, number}
var _you: Dictionary
var _foe: Dictionary

var _timer_frame: HudParts.Ribbon
var _timer_lbl: Label
var _timer_red := false

var _callout: HudParts.Ribbon
var _callout_who: Label
var _callout_name: Label
var _callout_tween: Tween

var _astra_slots: Array[Dictionary] = []
var _arrows: HudParts.Arrows
var _reload_btn: HudParts.RoundButton

var _result_overlay: Control
var _result_ribbon: HudParts.Ribbon
var _result_portrait: HudParts.Portrait
var _result_title: Label
var _result_again: Button
var _result_leave: Button
var _war_title := ""
var _result_gold: Material
var _result_sub: Label
var _result_tween: Tween

# Mobile touch controls
var _mobile_controls: Control
var _joystick: _VirtualJoystick
var _astra_bar: Control
var _cancel_zone: HudParts.RoundButton
var _bow_cluster: Control
var _pause_help: GridContainer
var _pause_tip: Label
var _resume_btn: Button
var _melee_buttons: Dictionary = {}
var _fire_charge_ring: HudParts.RoundButton  # the fire button
var _aim_touch_index: int = -1
var _button_touches: Dictionary = {}

# Battle feedback & pause
var _vignette: TextureRect
var _vignette_tween: Tween
var _feedback_lbl: Label
var _feedback_tween: Tween
var _pause_overlay: Control

# Crosshair reticle
var _reticle: _ArcheryReticle

var _equipped_astras: Array[String] = ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_crosshair()
	_build_top_bar()
	_build_callout_banner()
	_build_bottom_right_bar()
	_build_mobile_controls()
	_build_result_overlay()

	# Populate defaults from GameState if available
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var p_id := str(gs.get("selected_player_char"))
		var o_id := str(gs.get("selected_opponent_char"))
		var p_disp := str(gs.get("player_name"))
		var astras_v: Variant = gs.get("selected_astras")
		var astras_arr: Array = astras_v if astras_v is Array and astras_v.size() == 5 else _equipped_astras
		setup_match(p_id if p_id != "" else "arjuna", o_id if o_id != "" else "karna", astras_arr, p_disp, "")
	else:
		setup_match("arjuna", "karna", _equipped_astras)

	_build_battle_feedback()
	_build_pause_overlay()
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	set_mobile_controls_visible(is_mobile)


func _unhandled_input(event: InputEvent) -> void:
	# A laptop with a touchscreen gets the touch layout on its first real touch.
	if event is InputEventScreenTouch and _mobile_controls != null and not _mobile_controls.visible:
		set_mobile_controls_visible(true)
		touch_detected.emit()
	# Allow dragging on open right-half screen space for camera/aim adjustment on touch devices
	if _mobile_controls == null or not _mobile_controls.visible:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed and _aim_touch_index == -1 and te.position.x > size.x * 0.48:
			_aim_touch_index = te.index
		elif not te.pressed and te.index == _aim_touch_index:
			_aim_touch_index = -1
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _aim_touch_index:
			aim_dragged.emit(de.relative.x)
			aim_dragged_2d.emit(de.relative)


func _build_crosshair() -> void:
	_reticle = _ArcheryReticle.new()
	_reticle.set_anchors_preset(Control.PRESET_CENTER)
	_reticle.offset_left = -60.0
	_reticle.offset_top = -60.0
	_reticle.offset_right = 60.0
	_reticle.offset_bottom = 60.0
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reticle)


func _build_top_bar() -> void:
	_you = _build_unit_frame(true)
	_foe = _build_unit_frame(false)

	_timer_frame = HudParts.Ribbon.new()
	_timer_frame.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer_frame.offset_left = -105.0
	_timer_frame.offset_right = 105.0
	_timer_frame.offset_top = SAFE_PAD_Y
	_timer_frame.offset_bottom = SAFE_PAD_Y + 48.0
	add_child(_timer_frame)
	_timer_lbl = EpicUI.text("5:00", 32, EpicUI.GOLD, true)
	_timer_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_frame.add_child(_timer_lbl)


func _build_unit_frame(is_player: bool) -> Dictionary:
	const W := 410.0
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_TOP_LEFT if is_player else Control.PRESET_TOP_RIGHT)
	root.offset_left = SAFE_PAD_X if is_player else -SAFE_PAD_X - W
	root.offset_right = root.offset_left + W
	root.offset_top = SAFE_PAD_Y
	root.offset_bottom = SAFE_PAD_Y + 92.0
	add_child(root)
	# `x` is counted from the portrait's side.
	var put := func(c: Control, x: float, y: float, size_: Vector2) -> void:
		c.position = Vector2(x if is_player else W - x - size_.x, y)
		c.size = size_
		root.add_child(c)

	var who := EpicUI.text("", 21, EpicUI.IVORY, true)
	who.add_theme_constant_override("outline_size", 6)
	who.add_theme_color_override("font_outline_color", Color(HudParts.INK, 0.8))
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_player else HORIZONTAL_ALIGNMENT_RIGHT
	put.call(who, 102.0, 1.0, Vector2(300, 30))
	var life := HudParts.Bar.new()
	life.color = HudParts.LIFE if is_player else HudParts.FOE
	life.mirrored = not is_player
	put.call(life, 88.0, 35.0, Vector2(318, 21))
	var number := EpicUI.text("", 16, Color.WHITE)
	number.add_theme_constant_override("outline_size", 5)
	number.add_theme_color_override("font_outline_color", Color(HudParts.INK, 0.9))
	number.horizontal_alignment = who.horizontal_alignment
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	put.call(number, 106.0, 34.0, Vector2(200, 22))
	var energy := HudParts.Bar.new()
	energy.color = HudParts.ENERGY
	energy.mirrored = not is_player
	energy.trail = false
	put.call(energy, 88.0, 63.0, Vector2(236, 9))
	var portrait := HudParts.Portrait.new()
	portrait.ring = HudParts.LIFE if is_player else HudParts.FOE
	put.call(portrait, 0.0, 0.0, Vector2(92, 92))
	return {"root": root, "portrait": portrait, "name": who, "life": life, "energy": energy, "number": number}


func _build_callout_banner() -> void:
	_callout = HudParts.Ribbon.new()
	_callout.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_callout.offset_left = -330.0
	_callout.offset_right = 330.0
	_callout.offset_top = 104.0
	_callout.offset_bottom = 180.0
	_callout.pivot_offset = Vector2(330, 38)
	_callout.visible = false
	add_child(_callout)
	_callout_who = EpicUI.text("", 17, EpicUI.MUTED)
	_callout_name = EpicUI.text("", 38, EpicUI.GOLD, true)
	for l: Label in [_callout_who, _callout_name]:
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_callout.add_child(l)
	_callout_who.offset_top = 4.0
	_callout_name.offset_top = 21.0


func _build_bottom_right_bar() -> void:
	_astra_bar = Control.new()
	_astra_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_astra_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_astra_bar)

	_arrows = HudParts.Arrows.new()
	_astra_bar.add_child(_arrows)

	for i in 5:
		var slot := HudParts.AstraSlot.new()
		slot.key = str(i + 1)
		_astra_bar.add_child(slot)
		var down := func() -> void: astra_button_down.emit(i)
		var up := func() -> void: astra_button_up.emit(false)
		slot.button_down.connect(down)
		slot.button_up.connect(up)
		_bind_touch(slot, down, up, true, func() -> void: astra_button_up.emit(true))
		_astra_slots.append({"panel": slot})

	_reload_btn = HudParts.RoundButton.make("", "", 72.0, EpicUI.GOLD)
	_reload_btn.picture = _load_texture_safe(QUIVER_ICON_PATH)
	_reload_btn.key = "R"
	var reload := func() -> void: reload_pressed.emit()
	_reload_btn.pressed.connect(reload)
	_bind_touch(_reload_btn, reload)
	_astra_bar.add_child(_reload_btn)

	# Sliding the aiming thumb onto this calls the astra off.
	_cancel_zone = HudParts.RoundButton.make("cancel", "CANCEL", 104.0, HudParts.FOE)
	_cancel_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cancel_zone.visible = false
	_astra_bar.add_child(_cancel_zone)
	_place(_cancel_zone, Vector2(92, 520), Vector2(104, 104))


## Puts a control's centre `at` pixels left of and above the bottom right corner.
func _place(c: Control, at: Vector2, d: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	c.custom_minimum_size = d
	c.offset_left = -at.x - d.x * 0.5
	c.offset_right = -at.x + d.x * 0.5
	c.offset_top = -at.y - d.y * 0.5
	c.offset_bottom = -at.y + d.y * 0.5
	c.pivot_offset = d * 0.5


## A row in the corner for keyboards; for thumbs, two arcs around the fire button.
func _lay_out(touch: bool) -> void:
	var arrows_size := Vector2(HudParts.Arrows.STEP * 12 + 34.0, 24)
	for i in 5:
		var slot: HudParts.AstraSlot = _astra_slots[i]["panel"]
		slot.disc = touch
		if touch:
			_place(slot, _around_fire(262.0, -9.0 + 24.5 * i), Vector2(82, 82))
		else:
			_place(slot, Vector2(SAFE_PAD_X + 72.0 + 10.0 + 33.0 + 76.0 * (4 - i), SAFE_PAD_Y + 40.0), Vector2(66, 66))
	if touch:
		_place(_reload_btn, _around_fire(160.0, 45.0), Vector2(78, 78))
		_place(_arrows, Vector2(FIRE_AT.x + 262.0 + 60.0 + arrows_size.x * 0.5, 34.0), arrows_size)
	else:
		_place(_reload_btn, Vector2(SAFE_PAD_X + 36.0, SAFE_PAD_Y + 40.0), Vector2(72, 72))
		_place(_arrows, Vector2(SAFE_PAD_X + arrows_size.x * 0.5, SAFE_PAD_Y + 100.0), arrows_size)


## 0 degrees is left of the fire button, 90 above it.
func _around_fire(radius: float, degrees: float) -> Vector2:
	return FIRE_AT + Vector2.from_angle(deg_to_rad(degrees)) * radius


## Shakes the button of an astra that cannot be used.
func refuse_astra(slot_index: int) -> void:
	_astra_slots[slot_index]["panel"].refuse()


func _build_mobile_controls() -> void:
	_mobile_controls = Control.new()
	_mobile_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mobile_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mobile_controls.visible = false
	add_child(_mobile_controls)

	# --- BOTTOM-LEFT: Multi-touch Virtual Joystick (left thumb movement) ---
	_joystick = _VirtualJoystick.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = SAFE_PAD_X + 6.0
	_joystick.offset_top = -(SAFE_PAD_Y + 158.0)
	_joystick.offset_right = SAFE_PAD_X + 158.0
	_joystick.offset_bottom = -(SAFE_PAD_Y + 6.0)
	_joystick.vector_changed.connect(func(v: Vector2) -> void: move_input_changed.emit(v))
	_mobile_controls.add_child(_joystick)

	_bow_cluster = Control.new()
	_bow_cluster.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bow_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mobile_controls.add_child(_bow_cluster)
	# In an arc around the resting thumb; the astras are in a wider one, see _lay_out().
	_fire_charge_ring = _add_round(_bow_cluster, "bow", "FIRE", FIRE_AT, 138.0, EpicUI.GOLD, func() -> void: fire_pressed.emit(), func() -> void: fire_released.emit(), true)
	_add_round(_bow_cluster, "dodge", "DODGE", _around_fire(160.0, 8.0), 88.0, HudParts.LIFE, func() -> void: dodge_pressed.emit())
	_add_round(_bow_cluster, "jump", "JUMP", _around_fire(160.0, 82.0), 88.0, HudParts.ENERGY, func() -> void: jump_pressed.emit())


## `at` is the distance of the button's centre from the bottom right corner.
func _add_round(parent: Control, sign_id: String, caption: String, at: Vector2, d: float, tint: Color, down: Callable, up: Callable = Callable(), aims := false) -> HudParts.RoundButton:
	var b := HudParts.RoundButton.make(sign_id, caption, d, tint)
	_place(b, at, Vector2(d, d))
	b.button_down.connect(down)
	if up.is_valid():
		b.button_up.connect(up)
	_bind_touch(b, down, up, aims)
	parent.add_child(b)
	return b


func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.visible = false
	add_child(_result_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(HudParts.INK, 0.55)
	_result_overlay.add_child(dim)
	_result_ribbon = HudParts.Ribbon.new()
	_result_ribbon.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_result_ribbon.offset_top = -150.0
	_result_ribbon.offset_bottom = 190.0
	_result_ribbon.strength = 0.92
	_result_overlay.add_child(_result_ribbon)

	_result_portrait = HudParts.Portrait.new()
	_result_portrait.set_anchors_preset(Control.PRESET_CENTER)
	_result_portrait.offset_left = -75.0
	_result_portrait.offset_right = 75.0
	_result_portrait.offset_top = -240.0
	_result_portrait.offset_bottom = -90.0
	_result_overlay.add_child(_result_portrait)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.offset_top = -92.0
	vb.offset_bottom = 170.0
	vb.add_theme_constant_override("separation", 10)
	_result_overlay.add_child(vb)
	_result_title = EpicUI.gold("VICTORY", 76)
	_result_gold = _result_title.material
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_result_title)
	_result_sub = EpicUI.text("", 20)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_result_sub)
	vb.add_child(EpicUI.gap(2))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)
	# No focus here: a thumb still on Space must not choose.
	var again := EpicUI.button("REMATCH", true, Vector2(230, 56))
	again.focus_mode = Control.FOCUS_NONE
	_result_again = again
	again.pressed.connect(func() -> void:
		if again.text != "CONTINUE":
			get_node("/root/AudioManager").play_narrator("rematch")
		rematch_requested.emit())
	row.add_child(again)
	var leave := EpicUI.button("RETURN TO MENU", false, Vector2(230, 56))
	leave.focus_mode = Control.FOCUS_NONE
	leave.pressed.connect(func() -> void: menu_requested.emit())
	row.add_child(leave)
	_result_leave = leave


# ---------------------------------------------------------------------------
# Public API for arena.gd
# ---------------------------------------------------------------------------

func setup_match(
	player_char_id: String,
	opponent_char_id: String,
	astra_ids: Array,
	player_display_name: String = "",
	opponent_display_name: String = ""
) -> void:
	var p_name := player_display_name if player_display_name != "" else player_char_id.capitalize()
	var o_name := opponent_display_name if opponent_display_name != "" else opponent_char_id.capitalize()
	for side in [[_you, p_name, player_char_id], [_foe, o_name, opponent_char_id]]:
		side[0]["name"].text = side[1]
		side[0]["portrait"].portrait_tex = _load_texture_safe("res://assets/icons/portrait_%s.png" % side[2])

	_equipped_astras.clear()
	var gs := get_node_or_null("/root/GameState")
	for i in 5:
		var id := str(astra_ids[i]) if i < astra_ids.size() else "agneyastra"
		_equipped_astras.append(id)
		var slot: HudParts.AstraSlot = _astra_slots[i]["panel"]
		slot.picture = _load_texture_safe("res://assets/icons/astra_%s.png" % id)
		if gs:
			slot.cost = int(gs.get_astra(id)["energy_cost"])
			slot.tint = gs.get_astra(id)["color_primary"]
		slot.set_wait(0.0, 1.0)
		slot.queue_redraw()


func update_player_stats(hp: float, max_hp: float, energy: float, max_energy: float, quiver: int, max_quiver: int = 12) -> void:
	_set_bars(_you, hp, max_hp, energy, max_energy)
	_arrows.set_count(maxi(quiver, 0), max_quiver)
	for s in _astra_slots:
		s["panel"].set_affordable(energy >= s["panel"].cost)


func update_opponent_stats(hp: float, max_hp: float, energy: float, max_energy: float) -> void:
	_set_bars(_foe, hp, max_hp, energy, max_energy)


func _set_bars(side: Dictionary, hp: float, max_hp: float, energy: float, max_energy: float) -> void:
	for pair in [["life", hp, max_hp], ["energy", energy, max_energy]]:
		var bar: HudParts.Bar = side[pair[0]]
		if bar.value != pair[1] or bar.max_value != pair[2]:
			bar.max_value = pair[2]
			bar.value = pair[1]
	side["number"].text = str(int(ceil(maxf(hp, 0.0))))


func update_timer(seconds_left: float) -> void:
	var secs := maxi(int(ceil(seconds_left)), 0)
	_timer_lbl.text = "%d:%02d" % [secs / 60, secs % 60]
	var urgent := secs <= 30
	if urgent != _timer_red:
		_timer_red = urgent
		_timer_frame.accent = HudParts.FOE if urgent else EpicUI.GOLD
		_timer_lbl.add_theme_color_override("font_color", HudParts.FOE.lightened(0.3) if urgent else EpicUI.GOLD)


func update_astra_cooldown(slot_index: int, remaining: float, total: float) -> void:
	if slot_index >= 0 and slot_index < _astra_slots.size():
		_astra_slots[slot_index]["panel"].set_wait(remaining, total)


## The ring round the quiver closes while the hero reloads.
func set_reload_cooldown(remaining: float, total: float) -> void:
	_reload_btn.charge = 1.0 - remaining / total if remaining > 0.0 else 0.0


func show_astra_callout(caster_name: String, astra_name: String, accent_color: Color = EpicUI.GOLD) -> void:
	_callout_who.text = "%s calls" % caster_name
	_callout_name.text = astra_name
	_callout_name.add_theme_color_override("font_color", accent_color.lightened(0.45))
	_callout.accent = accent_color.lightened(0.15)
	_callout.visible = true
	if _callout_tween != null and _callout_tween.is_valid():
		_callout_tween.kill()
	_callout.modulate.a = 0.0
	_callout.scale = Vector2(1.25, 1.25)
	_callout_tween = create_tween()
	_callout_tween.tween_property(_callout, "modulate:a", 1.0, 0.14)
	_callout_tween.parallel().tween_property(_callout, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_callout_tween.tween_interval(1.4)
	_callout_tween.tween_property(_callout, "modulate:a", 0.0, 0.35)
	_callout_tween.tween_callback(_callout.hide)


## A battle of the eighteen days: the story goes on, or the fight is tried again.
func set_war_result(won: bool, title := "") -> void:
	_result_again.text = "CONTINUE" if won else "TRY AGAIN"
	_result_leave.text = "LEAVE THE FIELD"
	_war_title = title


func show_match_result(is_victory: bool, winner_name: String, subtitle: String = "") -> void:
	var draw := winner_name == "Draw"
	var color := EpicUI.IVORY if draw else (EpicUI.GOLD if is_victory else HudParts.FOE)
	_result_title.text = "DRAW" if draw else ("VICTORY" if is_victory else "DEFEAT")
	if is_victory and not _war_title.is_empty():
		_result_title.text = _war_title
	_result_title.material = _result_gold if is_victory and not draw else null
	_result_title.add_theme_color_override("font_color", Color.WHITE if is_victory and not draw else color.lightened(0.12))
	_result_ribbon.accent = color
	_result_portrait.visible = not draw
	_result_portrait.ring = color
	_result_portrait.portrait_tex = (_you if is_victory else _foe)["portrait"].portrait_tex
	_result_sub.text = subtitle
	_result_overlay.visible = true
	_result_overlay.move_to_front()
	_mobile_controls.modulate.a = 0.0
	_astra_bar.modulate.a = 0.0
	_callout.visible = false
	if _melee_buttons.has("special"):
		_melee_buttons["special"]["button"].visible = false
	if _reticle != null:
		_reticle.visible = false
	if _result_tween:
		_result_tween.kill()
	_result_overlay.modulate.a = 0.0
	_result_tween = create_tween()
	_result_tween.tween_property(_result_overlay, "modulate:a", 1.0, 0.45)


func update_crosshair(draw_ratio: float, is_locked_on: bool = false, tint: Color = Color(0.95, 0.78, 0.32), perfect: bool = false) -> void:
	if _reticle == null:
		return
	_reticle.target_draw_ratio = clampf(draw_ratio, 0.0, 1.0)
	_reticle.is_locked_on = is_locked_on
	_reticle.perfect = perfect
	if _fire_charge_ring != null:
		_fire_charge_ring.charge = draw_ratio
		_fire_charge_ring.queue_redraw()
	_reticle.astra_tint = tint
	_reticle.queue_redraw()


func notify_hit_confirm(is_crit: bool = false) -> void:
	if _reticle != null:
		_reticle.trigger_hit(is_crit)


## Swap the archery controls for the mace duel's. `specs`: [id, caption, offset from the
## bottom-right corner to the button centre, diameter, colour, on_down, on_up].
func set_melee_mode(specs: Array, help: String) -> void:
	_astra_bar.visible = false
	_bow_cluster.visible = false
	_reticle.queue_free()
	_reticle = null
	_set_help(help)
	for s in specs:
		var sign_id: String = {"light": "mace", "leap": "jump", "special": "quake" if s[1].begins_with("QUAKE") else "vajra"}.get(s[0], s[0])
		# The special is worth seeing on every platform; the rest are touch only.
		var special: bool = s[0] == "special"
		var b := _add_round(self if special else _mobile_controls, sign_id, s[1], s[2], s[3], s[4], s[5], s[6])
		if special:
			move_child(b, 1)
			b.key = "" if is_touch_mode() else "R"
		_melee_buttons[s[0]] = {"button": b}


## ratio 1 = ready.
func set_melee_ready(id: String, ratio: float) -> void:
	var b: HudParts.RoundButton = _melee_buttons[id]["button"]
	b.charge = ratio
	b.modulate.a = 1.0 if ratio >= 1.0 else 0.62


func set_mobile_controls_visible(visible_flag: bool) -> void:
	_mobile_controls.visible = visible_flag
	_lay_out(visible_flag)
	# Key names mean nothing on a phone.
	for i in _astra_slots.size():
		_astra_slots[i]["panel"].key = "" if visible_flag else str(i + 1)
		_astra_slots[i]["panel"].queue_redraw()
	for b in [_reload_btn, _melee_buttons.get("special", {}).get("button")]:
		if b:
			b.key = "" if visible_flag else "R"
			b.queue_redraw()


## Buttons only understand the mouse, and only one finger can emulate it, so
## combat buttons listen for real touches to allow moving, aiming and firing together.
## With `on_cancel` the button is an astra's: sliding steers after a small slip, and may end on the cancel zone.
func _bind_touch(btn: Button, on_down: Callable, on_up: Callable = Callable(), drag_aims: bool = false, on_cancel: Callable = Callable()) -> void:
	btn.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed:
				_button_touches[event.index] = {"up": on_up, "aim": drag_aims, "button": btn, "cancel": on_cancel, "slip": Vector2.ZERO, "time": 0.0}
				if "held" in btn:
					btn.held = true
				on_down.call()
			btn.accept_event()
	)


func _process(delta: float) -> void:
	var shown := false
	for t: Dictionary in _button_touches.values():
		t["time"] += delta
		shown = shown or (t["cancel"].is_valid() and (t["time"] > 0.16 or t["slip"].length() > SLIP))
	_cancel_zone.visible = shown


const SLIP := 9.0


func _input(event: InputEvent) -> void:
	# Releases and drags are tracked globally: the finger may have slid off the button.
	if event is InputEventScreenTouch and not event.pressed and _button_touches.has(event.index):
		_end_touch(event.index, _cancel_zone.visible and _on_cancel_zone(event.position))
	elif event is InputEventScreenDrag and _button_touches.has(event.index) and _button_touches[event.index]["aim"]:
		var t: Dictionary = _button_touches[event.index]
		if t["cancel"].is_valid():
			_cancel_zone.held = _on_cancel_zone(event.position)
			if t["slip"].length() <= SLIP:
				t["slip"] += event.relative
				return
		else:
			t["button"].slide(event.relative)
		aim_dragged_2d.emit(event.relative)


func _on_cancel_zone(at: Vector2) -> bool:
	return _cancel_zone.get_global_rect().grow(12.0).has_point(at)


func _end_touch(index: int, cancelled: bool) -> void:
	var t: Dictionary = _button_touches[index]
	_button_touches.erase(index)
	if "held" in t["button"]:
		t["button"].held = false
	_cancel_zone.held = false
	var end: Callable = t["cancel"] if cancelled and t["cancel"].is_valid() else t["up"]
	if end.is_valid():
		end.call()


func release_all_touches() -> void:
	for i in _button_touches.keys():
		_end_touch(i, true)
	_aim_touch_index = -1
	_joystick._reset()


func is_touch_mode() -> bool:
	return _mobile_controls != null and _mobile_controls.visible


func _build_battle_feedback() -> void:
	_vignette = TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.7, 0.02, 0.0, 0.0), Color(0.7, 0.02, 0.0, 0.85)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	_vignette.texture = tex
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	move_child(_vignette, 0)

	_feedback_lbl = Label.new()
	_feedback_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
	_feedback_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_feedback_lbl.offset_left = -420.0
	_feedback_lbl.offset_right = 420.0
	_feedback_lbl.offset_top = 58.0
	_feedback_lbl.offset_bottom = 96.0
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_lbl.add_theme_font_size_override("font_size", 24)
	_feedback_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.01, 0.95))
	_feedback_lbl.add_theme_constant_override("outline_size", 6)
	_feedback_lbl.modulate.a = 0.0
	add_child(_feedback_lbl)


## Short combat word under the crosshair: PERFECT, EVADED, HEADSHOT...
func show_feedback(text: String, color: Color = GOLD_BRIGHT, seconds: float = 0.55) -> void:
	_feedback_lbl.text = text
	_feedback_lbl.add_theme_color_override("font_color", color)
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_lbl.modulate.a = 1.0
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(seconds)
	_feedback_tween.tween_property(_feedback_lbl, "modulate:a", 0.0, 0.3)


func flash_damage(strength: float) -> void:
	if _vignette_tween != null and _vignette_tween.is_valid():
		_vignette_tween.kill()
	_vignette.modulate.a = clampf(strength, 0.25, 0.9)
	_vignette_tween = create_tween()
	_vignette_tween.tween_property(_vignette, "modulate:a", 0.0, 0.55)


func _build_pause_overlay() -> void:
	var pause_btn := HudParts.RoundButton.make("pause", "", 50.0, EpicUI.GOLD)
	pause_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = 116.0
	pause_btn.offset_right = 166.0
	pause_btn.offset_top = SAFE_PAD_Y - 1.0
	pause_btn.offset_bottom = SAFE_PAD_Y + 49.0
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	_bind_touch(pause_btn, func() -> void: pause_pressed.emit())
	add_child(pause_btn)

	var dim := ColorRect.new()
	dim.color = Color(HudParts.INK, 0.62)
	_pause_overlay = dim
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)
	var card := EpicUI.glass(Vector2(46, 30))
	(card.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.90
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)
	var title := EpicUI.gold("PAUSED", 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	_pause_help = GridContainer.new()
	_pause_help.columns = 4
	_pause_help.add_theme_constant_override("h_separation", 18)
	_pause_help.add_theme_constant_override("v_separation", 8)
	vb.add_child(_pause_help)
	_pause_tip = EpicUI.text("", 17, EpicUI.MUTED)
	_pause_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_pause_tip)
	_set_help("Mouse  aim        Left button / Space  hold, then release\nW A S D  move        Q / Ctrl  dodge\nShift  jump        1 - 5  astras: tap, or hold to aim\nR  reload        Right button  call off the astra\nEsc  pause")
	vb.add_child(EpicUI.gap(4))
	for d in [["RESUME", pause_pressed, true], ["RETURN TO MENU", menu_requested, false]]:
		var b := EpicUI.button(d[0], d[2], Vector2(300, 54))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var sig: Signal = d[1]
		b.pressed.connect(func() -> void: sig.emit())
		vb.add_child(b)
		if d[2]:
			_resume_btn = b


## "Key  what it does", pairs parted by a line break or eight spaces; after an empty line, a tip.
func _set_help(help: String) -> void:
	for c in _pause_help.get_children():
		c.free()
	var parts := help.split("\n\n")
	_pause_tip.text = parts[1] if parts.size() > 1 else ""
	_pause_tip.visible = parts.size() > 1
	for pair in parts[0].replace("\n", "        ").split("        ", false):
		var cut := pair.strip_edges().split("  ", false, 1)
		_pause_help.add_child(EpicUI.text(cut[0], 17, EpicUI.GOLD))
		var what := EpicUI.text(cut[1].strip_edges() if cut.size() > 1 else "", 17)
		what.custom_minimum_size.x = 170
		_pause_help.add_child(what)


func set_paused(paused: bool) -> void:
	_pause_overlay.visible = paused
	_pause_help.visible = not is_touch_mode()
	_callout.modulate.a = 0.0 if paused else _callout.modulate.a
	if paused:
		_pause_overlay.move_to_front()
		_resume_btn.grab_focus()
	if _reticle != null:
		_reticle.visible = not paused and not _result_overlay.visible


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null
