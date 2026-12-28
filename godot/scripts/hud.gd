extends Control

# Mahayudha — In-Game Battle HUD
# Faithful to the Mahabharata reference screenshots, upgraded for wide mobile screens:
#   Top-Left:      Gold-framed circular portrait + Name + Level badge (5) + Emerald HP + Sapphire Energy
#   Top-Center:    Ornate dark-gold octagonal timer (05:00 countdown)
#   Top-Right:     Gold-framed circular portrait + Name + Level badge (5) + Crimson HP + Sapphire Energy
#   Center-Bottom: Dramatic floating Astra chant banner ("Arjuna: Nagastra!")
#   Bottom-Left:   Multi-touch Virtual Joystick (tracks touch index + mouse drag for testing)
#   Bottom-Right:  Ergonomic combat cluster (FIRE BOW hold-to-draw, DODGE, JUMP)
#                  above the 5 Astra icon buttons (1–5), Quiver counter, and circular R reload badge.
#   Victory/Defeat Overlay: Grand banner + Rematch + Return to Menu.

signal astra_button_pressed(slot_index: int)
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

const GOLD := Color(0.847, 0.663, 0.267, 1.0)         # #D8A944
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)  # #F6D57B
const GOLD_DARK := Color(0.42, 0.31, 0.12, 1.0)
const OBSIDIAN := Color(0.045, 0.055, 0.102, 0.90)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const EMERALD := Color(0.14, 0.80, 0.44, 1.0)
const EMERALD_DARK := Color(0.06, 0.24, 0.14, 0.92)
const CRIMSON := Color(0.86, 0.20, 0.20, 1.0)
const CRIMSON_DARK := Color(0.28, 0.06, 0.07, 0.92)
const SAPPHIRE := Color(0.20, 0.56, 0.96, 1.0)
const SAPPHIRE_DARK := Color(0.06, 0.14, 0.28, 0.92)

const QUIVER_ICON_PATH := "res://assets/icons/icon_quiver.png"
const SAFE_PAD_X := 22.0
const SAFE_PAD_Y := 14.0

# ---------------------------------------------------------------------------
# Custom vector widgets (crisp at any mobile DPI / expand aspect ratio)
# ---------------------------------------------------------------------------

class _OctagonTimerFrame extends Control:
	var alert_mode: bool = false

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var cx: float = w * 0.5
		var cut_x: float = w * 0.18
		var cut_y: float = h * 0.26
		var outer := PackedVector2Array([
			Vector2(cut_x, 0.0),
			Vector2(w - cut_x, 0.0),
			Vector2(w, cut_y),
			Vector2(w, h - cut_y),
			Vector2(w - cut_x, h),
			Vector2(cut_x, h),
			Vector2(0.0, h - cut_y),
			Vector2(0.0, cut_y),
		])
		draw_colored_polygon(outer, Color(0.045, 0.052, 0.092, 0.94))
		var border_col := Color(0.95, 0.30, 0.24, 1.0) if alert_mode else Color(0.847, 0.663, 0.267, 1.0)
		var closed := outer.duplicate()
		closed.append(outer[0])
		draw_polyline(closed, border_col, 3.0, true)

		var inset := 5.0
		var inner := PackedVector2Array([
			Vector2(cut_x + inset * 0.6, inset),
			Vector2(w - cut_x - inset * 0.6, inset),
			Vector2(w - inset, cut_y + inset * 0.5),
			Vector2(w - inset, h - cut_y - inset * 0.5),
			Vector2(w - cut_x - inset * 0.6, h - inset),
			Vector2(cut_x + inset * 0.6, h - inset),
			Vector2(inset, h - cut_y - inset * 0.5),
			Vector2(inset, cut_y + inset * 0.5),
			Vector2(cut_x + inset * 0.6, inset),
		])
		draw_polyline(inner, Color(border_col.r, border_col.g, border_col.b, 0.45), 1.2, true)
		draw_circle(Vector2(cx, 3.0), 2.5, Color(0.965, 0.835, 0.482, 0.9))
		draw_circle(Vector2(cx, h - 3.0), 2.5, Color(0.965, 0.835, 0.482, 0.9))


class _CirclePortraitFrame extends Control:
	var ring_color: Color = Color(0.847, 0.663, 0.267, 1.0)
	var bg_color: Color = Color(0.08, 0.09, 0.16, 0.96)
	var portrait_tex: Texture2D = null

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5 - 3.0
		var center := size * 0.5
		draw_circle(center, r + 2.0, Color(0.02, 0.02, 0.04, 0.92))
		draw_circle(center, r, bg_color)
		if portrait_tex != null:
			# Fill the whole ring, framed on the hero's face.
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var v := Vector2.from_angle(TAU * i / 48.0)
				pts.append(center + v * (r - 3.0))
				uvs.append(Vector2(0.5, 0.36) + v * 0.30)
			draw_colored_polygon(pts, Color.WHITE, uvs, portrait_tex)
		draw_arc(center, r, 0.0, TAU, 48, ring_color, 4.0, true)
		draw_arc(center, r - 4.0, 0.0, TAU, 48, Color(0.965, 0.835, 0.482, 0.55), 1.4, true)


class _RadialCooldownOverlay extends Control:
	var ratio: float = 0.0
	var is_circle: bool = false

	func _draw() -> void:
		if ratio <= 0.005:
			return
		var col := Color(0.02, 0.02, 0.05, 0.72)
		if is_circle:
			var center := size * 0.5
			var rad: float = minf(size.x, size.y) * 0.5
			var steps := maxi(4, int(ceil(ratio * 32.0)))
			var pts := PackedVector2Array([center])
			var start_a := -PI * 0.5
			var end_a := start_a + TAU * clampf(ratio, 0.0, 1.0)
			for i in range(steps + 1):
				var a := lerpf(start_a, end_a, float(i) / float(steps))
				pts.append(center + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, col)
		else:
			var h_fill: float = size.y * clampf(ratio, 0.0, 1.0)
			draw_rect(Rect2(0.0, size.y - h_fill, size.x, h_fill), col)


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
		draw_circle(center, base_r + 3.0, Color(0.015, 0.02, 0.04, 0.62))
		draw_circle(center, base_r, Color(0.045, 0.055, 0.105, 0.72))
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
			Color(0.24, 0.17, 0.06, 0.92) if is_active else Color(0.11, 0.12, 0.19, 0.88)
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


class _HoldChargeRing extends Control:
	var active: bool = false
	var charge: float = 0.0

	func _draw() -> void:
		if charge <= 0.01:
			return
		var center := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 3.0
		var end_a := -PI * 0.5 + TAU * charge
		draw_arc(center, rad, -PI * 0.5, end_a, 32, Color(1.0, 0.88, 0.44, 0.96), 4.5, true)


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


# Player UI nodes
var _p_portrait: _CirclePortraitFrame
var _p_fallback_lbl: Label
var _p_name_lbl: Label
var _p_level_lbl: Label
var _p_hp_bar: ProgressBar
var _p_hp_text: Label
var _p_en_bar: ProgressBar

# Opponent UI nodes
var _o_portrait: _CirclePortraitFrame
var _o_fallback_lbl: Label
var _o_name_lbl: Label
var _o_level_lbl: Label
var _o_hp_bar: ProgressBar
var _o_hp_text: Label
var _o_en_bar: ProgressBar

# Timer
var _timer_frame: _OctagonTimerFrame
var _timer_lbl: Label

# Astra callout banner
var _callout_panel: PanelContainer
var _callout_lbl: Label
var _callout_tween: Tween

# Bottom-right Astra bar + Quiver + R reload badge
var _astra_slots: Array[Dictionary] = []
var _quiver_lbl: Label
var _reload_cd_overlay: _RadialCooldownOverlay
var _reload_cd_lbl: Label

# Victory / Defeat overlay
var _result_overlay: Control
var _result_title: Label
var _result_sub: Label
var _result_card: PanelContainer

# Mobile touch controls
var _mobile_controls: Control
var _joystick: _VirtualJoystick
var _astra_bar: Control
var _bow_cluster: Control
var _pause_help: Label
var _melee_buttons: Dictionary = {}
var _fire_charge_ring: _HoldChargeRing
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
	# Anchor each panel explicitly to its corner/center-top so ultra-wide expand aspect has zero clipping.

	# --- TOP-LEFT: Player Status ---
	var p_data := _build_unit_frame(true)
	var p_root: HBoxContainer = p_data["root"]
	p_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	p_root.offset_left = SAFE_PAD_X
	p_root.offset_top = SAFE_PAD_Y
	p_root.offset_right = SAFE_PAD_X + 368.0
	p_root.offset_bottom = SAFE_PAD_Y + 84.0
	_p_portrait = p_data["portrait"]
	_p_fallback_lbl = p_data["fallback"]
	_p_name_lbl = p_data["name"]
	_p_level_lbl = p_data["level"]
	_p_hp_bar = p_data["hp_bar"]
	_p_hp_text = p_data["hp_text"]
	_p_en_bar = p_data["en_bar"]
	add_child(p_root)

	# --- TOP-CENTER: Ornate Octagonal Timer ---
	_timer_frame = _OctagonTimerFrame.new()
	_timer_frame.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer_frame.offset_left = -64.0
	_timer_frame.offset_top = SAFE_PAD_Y
	_timer_frame.offset_right = 64.0
	_timer_frame.offset_bottom = SAFE_PAD_Y + 54.0
	_timer_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timer_frame)

	_timer_lbl = Label.new()
	_timer_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_timer_lbl.text = "05:00"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 24)
	_timer_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	_timer_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.01, 0.95))
	_timer_lbl.add_theme_constant_override("outline_size", 3)
	_timer_frame.add_child(_timer_lbl)

	# --- TOP-RIGHT: Opponent Status ---
	var o_data := _build_unit_frame(false)
	var o_root: HBoxContainer = o_data["root"]
	o_root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	o_root.offset_left = -(SAFE_PAD_X + 368.0)
	o_root.offset_top = SAFE_PAD_Y
	o_root.offset_right = -SAFE_PAD_X
	o_root.offset_bottom = SAFE_PAD_Y + 84.0
	_o_portrait = o_data["portrait"]
	_o_fallback_lbl = o_data["fallback"]
	_o_name_lbl = o_data["name"]
	_o_level_lbl = o_data["level"]
	_o_hp_bar = o_data["hp_bar"]
	_o_hp_text = o_data["hp_text"]
	_o_en_bar = o_data["en_bar"]
	add_child(o_root)


func _build_unit_frame(is_player: bool) -> Dictionary:
	var root_hb := HBoxContainer.new()
	root_hb.custom_minimum_size = Vector2(368, 84)
	root_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_hb.add_theme_constant_override("separation", 10)

	# Circular gold portrait with level badge
	var port_holder := Control.new()
	port_holder.custom_minimum_size = Vector2(78, 78)
	port_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var portrait := _CirclePortraitFrame.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.ring_color = GOLD_BRIGHT if is_player else CRIMSON.lightened(0.18)
	portrait.bg_color = Color(0.05, 0.10, 0.16, 0.96) if is_player else Color(0.16, 0.05, 0.07, 0.96)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_holder.add_child(portrait)

	var fallback_lbl := Label.new()
	fallback_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fallback_lbl.add_theme_font_size_override("font_size", 28)
	fallback_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	fallback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_holder.add_child(fallback_lbl)

	var lvl_badge := PanelContainer.new()
	lvl_badge.custom_minimum_size = Vector2(24, 24)
	lvl_badge.position = Vector2(52, 52) if is_player else Vector2(2, 52)
	lvl_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.07, 0.04, 0.98), GOLD_BRIGHT, 2, 12, 2, 0))
	port_holder.add_child(lvl_badge)

	var lvl_lbl := Label.new()
	lvl_lbl.text = "5"
	lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lvl_lbl.add_theme_font_size_override("font_size", 12)
	lvl_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	lvl_badge.add_child(lvl_lbl)

	# Bars column inside obsidian pill
	var bars_panel := PanelContainer.new()
	bars_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD, 1, 8, 12, 8))

	var bars_vb := VBoxContainer.new()
	bars_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_vb.add_theme_constant_override("separation", 4)
	bars_panel.add_child(bars_vb)

	var name_lbl := Label.new()
	name_lbl.text = "Arjuna" if is_player else "Karna"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_player else HORIZONTAL_ALIGNMENT_RIGHT
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", IVORY)
	name_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	name_lbl.add_theme_constant_override("outline_size", 3)
	bars_vb.add_child(name_lbl)

	# HP Bar (Emerald for Player, Crimson for Opponent)
	var hp_holder := Control.new()
	hp_holder.custom_minimum_size = Vector2(246, 20)
	hp_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_vb.add_child(hp_holder)

	var hp_bar := ProgressBar.new()
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.min_value = 0.0
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.show_percentage = false
	hp_bar.fill_mode = ProgressBar.FILL_BEGIN_TO_END if is_player else ProgressBar.FILL_END_TO_BEGIN
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_theme_stylebox_override("background", _make_bar_bg(EMERALD_DARK if is_player else CRIMSON_DARK))
	hp_bar.add_theme_stylebox_override("fill", _make_bar_fill(EMERALD if is_player else CRIMSON))
	hp_holder.add_child(hp_bar)

	var hp_text := Label.new()
	hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_text.text = "100 / 100"
	hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_text.add_theme_font_size_override("font_size", 13)
	hp_text.add_theme_color_override("font_color", Color.WHITE)
	hp_text.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	hp_text.add_theme_constant_override("outline_size", 3)
	hp_holder.add_child(hp_text)

	# Energy Bar (Sapphire Blue for both)
	var en_bar := ProgressBar.new()
	en_bar.custom_minimum_size = Vector2(246, 11)
	en_bar.min_value = 0.0
	en_bar.max_value = 100.0
	en_bar.value = 100.0
	en_bar.show_percentage = false
	en_bar.fill_mode = ProgressBar.FILL_BEGIN_TO_END if is_player else ProgressBar.FILL_END_TO_BEGIN
	en_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en_bar.add_theme_stylebox_override("background", _make_bar_bg(SAPPHIRE_DARK))
	en_bar.add_theme_stylebox_override("fill", _make_bar_fill(SAPPHIRE))
	bars_vb.add_child(en_bar)

	if is_player:
		root_hb.add_child(port_holder)
		root_hb.add_child(bars_panel)
	else:
		root_hb.add_child(bars_panel)
		root_hb.add_child(port_holder)

	return {
		"root": root_hb,
		"portrait": portrait,
		"fallback": fallback_lbl,
		"name": name_lbl,
		"level": lvl_lbl,
		"hp_bar": hp_bar,
		"hp_text": hp_text,
		"en_bar": en_bar,
	}


func _build_callout_banner() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -182
	holder.offset_bottom = -126
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)

	_callout_panel = PanelContainer.new()
	_callout_panel.visible = false
	_callout_panel.modulate.a = 0.0
	_callout_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.04, 0.08, 0.90), GOLD_BRIGHT, 2, 10, 26, 8))
	holder.add_child(_callout_panel)

	_callout_lbl = Label.new()
	_callout_lbl.text = "Arjuna: Nagastra!"
	_callout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_lbl.add_theme_font_size_override("font_size", 24)
	_callout_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	_callout_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.01, 0.95))
	_callout_lbl.add_theme_constant_override("outline_size", 4)
	_callout_panel.add_child(_callout_lbl)


func _build_bottom_right_bar() -> void:
	var br_vb := VBoxContainer.new()
	br_vb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_vb.offset_left = -(SAFE_PAD_X + 448.0)
	br_vb.offset_top = -(SAFE_PAD_Y + 120.0)
	br_vb.offset_right = -SAFE_PAD_X
	br_vb.offset_bottom = -SAFE_PAD_Y
	_astra_bar = br_vb
	br_vb.alignment = BoxContainer.ALIGNMENT_END
	br_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vb.add_theme_constant_override("separation", 8)
	add_child(br_vb)

	# Row: Quiver badge (aligned right above Astra bar)
	var q_row := HBoxContainer.new()
	q_row.alignment = BoxContainer.ALIGNMENT_END
	q_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vb.add_child(q_row)

	var q_panel := PanelContainer.new()
	q_panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD, 1, 8, 10, 4))
	q_row.add_child(q_panel)

	var q_hb := HBoxContainer.new()
	q_hb.add_theme_constant_override("separation", 6)
	q_panel.add_child(q_hb)

	var q_tex := _load_texture_safe(QUIVER_ICON_PATH)
	if q_tex != null:
		var q_tr := TextureRect.new()
		q_tr.texture = q_tex
		q_tr.custom_minimum_size = Vector2(22, 22)
		q_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		q_hb.add_child(q_tr)
	else:
		var q_glyph := Label.new()
		q_glyph.text = "🏹"
		q_hb.add_child(q_glyph)

	_quiver_lbl = Label.new()
	_quiver_lbl.text = "x 12"
	_quiver_lbl.add_theme_font_size_override("font_size", 15)
	_quiver_lbl.add_theme_color_override("font_color", IVORY)
	q_hb.add_child(_quiver_lbl)

	# Row: 5 Astra Icon Buttons (1–5) + Circular R Reload/Ultimate Badge
	var bar_hb := HBoxContainer.new()
	bar_hb.alignment = BoxContainer.ALIGNMENT_END
	bar_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_hb.add_theme_constant_override("separation", 8)
	br_vb.add_child(bar_hb)

	_astra_slots.clear()
	for i in range(5):
		var slot_ctrl := PanelContainer.new()
		slot_ctrl.custom_minimum_size = Vector2(62, 62)
		slot_ctrl.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.12, 0.94), GOLD, 2, 8, 2, 2))
		bar_hb.add_child(slot_ctrl)

		var icon_tr := TextureRect.new()
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_ctrl.add_child(icon_tr)

		var fallback_lbl := Label.new()
		fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_lbl.add_theme_font_size_override("font_size", 16)
		fallback_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
		fallback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_ctrl.add_child(fallback_lbl)

		var cd_overlay := _RadialCooldownOverlay.new()
		cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_ctrl.add_child(cd_overlay)

		var cd_lbl := Label.new()
		cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 16)
		cd_lbl.add_theme_color_override("font_color", Color.WHITE)
		cd_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		cd_lbl.add_theme_constant_override("outline_size", 2)
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_ctrl.add_child(cd_lbl)

		var key_badge := Label.new()
		key_badge.text = str(i + 1)
		key_badge.position = Vector2(5, 2)
		key_badge.add_theme_font_size_override("font_size", 11)
		key_badge.add_theme_color_override("font_color", GOLD_BRIGHT)
		key_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		key_badge.add_theme_constant_override("outline_size", 2)
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_ctrl.add_child(key_badge)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.focus_mode = Control.FOCUS_NONE
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		var idx := i
		click_btn.pressed.connect(func() -> void: astra_button_pressed.emit(idx))
		_bind_touch(click_btn, func() -> void: astra_button_pressed.emit(idx))
		slot_ctrl.add_child(click_btn)

		_astra_slots.append({
			"panel": slot_ctrl,
			"icon": icon_tr,
			"fallback": fallback_lbl,
			"cd_overlay": cd_overlay,
			"cd_lbl": cd_lbl,
		})

	# Circular R reload / ultimate badge
	var r_holder := PanelContainer.new()
	r_holder.custom_minimum_size = Vector2(66, 66)
	r_holder.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.10, 0.04, 0.96), GOLD_BRIGHT, 3, 33, 2, 2))
	bar_hb.add_child(r_holder)

	var r_lbl := Label.new()
	r_lbl.text = "R"
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r_lbl.add_theme_font_size_override("font_size", 25)
	r_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_holder.add_child(r_lbl)

	_reload_cd_overlay = _RadialCooldownOverlay.new()
	_reload_cd_overlay.is_circle = true
	_reload_cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reload_cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_holder.add_child(_reload_cd_overlay)

	_reload_cd_lbl = Label.new()
	_reload_cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reload_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reload_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reload_cd_lbl.add_theme_font_size_override("font_size", 14)
	_reload_cd_lbl.add_theme_color_override("font_color", Color.WHITE)
	_reload_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_holder.add_child(_reload_cd_lbl)

	var r_btn := Button.new()
	r_btn.flat = true
	r_btn.focus_mode = Control.FOCUS_NONE
	r_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	r_btn.pressed.connect(func() -> void: reload_pressed.emit())
	_bind_touch(r_btn, func() -> void: reload_pressed.emit())
	r_holder.add_child(r_btn)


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

	# --- BOTTOM-RIGHT: Ergonomic Combat Cluster (above Astra row & R badge) ---
	# Positioned cleanly above the bottom-right quiver/Astra strip so nothing overlaps.
	var cluster := HBoxContainer.new()
	cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cluster.offset_left = -(SAFE_PAD_X + 276.0)
	cluster.offset_top = -(SAFE_PAD_Y + 236.0)
	cluster.offset_right = -SAFE_PAD_X
	cluster.offset_bottom = -(SAFE_PAD_Y + 132.0)
	cluster.alignment = BoxContainer.ALIGNMENT_END
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.add_theme_constant_override("separation", 12)
	_mobile_controls.add_child(cluster)
	_bow_cluster = cluster

	# Secondary vertical pill: JUMP (top) + DODGE (bottom)
	var sec_col := VBoxContainer.new()
	sec_col.alignment = BoxContainer.ALIGNMENT_END
	sec_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sec_col.add_theme_constant_override("separation", 8)
	cluster.add_child(sec_col)

	var jump_btn := Button.new()
	jump_btn.text = "JUMP"
	jump_btn.focus_mode = Control.FOCUS_NONE
	jump_btn.custom_minimum_size = Vector2(68, 42)
	jump_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.06, 0.11, 0.18, 0.86), SAPPHIRE, 2, 21, 6, 4))
	jump_btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.14, 0.28, 0.44, 0.96), GOLD_BRIGHT, 2, 21, 6, 4))
	jump_btn.add_theme_color_override("font_color", IVORY)
	jump_btn.add_theme_font_size_override("font_size", 12)
	jump_btn.pressed.connect(func() -> void: jump_pressed.emit())
	_bind_touch(jump_btn, func() -> void: jump_pressed.emit())
	sec_col.add_child(jump_btn)

	var dodge_btn := Button.new()
	dodge_btn.text = "DODGE"
	dodge_btn.focus_mode = Control.FOCUS_NONE
	dodge_btn.custom_minimum_size = Vector2(68, 52)
	dodge_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.06, 0.14, 0.11, 0.88), EMERALD, 2, 26, 6, 4))
	dodge_btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.12, 0.30, 0.22, 0.96), GOLD_BRIGHT, 2, 26, 6, 4))
	dodge_btn.add_theme_color_override("font_color", IVORY)
	dodge_btn.add_theme_font_size_override("font_size", 12)
	dodge_btn.pressed.connect(func() -> void: dodge_pressed.emit())
	_bind_touch(dodge_btn, func() -> void: dodge_pressed.emit())
	sec_col.add_child(dodge_btn)

	# Primary right-thumb FIRE BOW hold-to-draw button with golden charge ring
	var fire_holder := Control.new()
	fire_holder.custom_minimum_size = Vector2(98, 98)
	fire_holder.size_flags_vertical = Control.SIZE_SHRINK_END
	fire_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.add_child(fire_holder)

	var fire_btn := Button.new()
	fire_btn.text = "FIRE\nBOW"
	fire_btn.focus_mode = Control.FOCUS_NONE
	fire_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	fire_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.22, 0.14, 0.05, 0.90), GOLD_BRIGHT, 3, 49, 8, 8))
	fire_btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.28, 0.18, 0.06, 0.94), GOLD_BRIGHT, 3, 49, 8, 8))
	fire_btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.46, 0.27, 0.07, 0.98), Color(1.0, 0.90, 0.56), 4, 49, 8, 8))
	fire_btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	fire_btn.add_theme_font_size_override("font_size", 15)
	fire_holder.add_child(fire_btn)

	_fire_charge_ring = _HoldChargeRing.new()
	_fire_charge_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fire_charge_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_holder.add_child(_fire_charge_ring)

	var down := func() -> void:
		_fire_charge_ring.active = true
		fire_pressed.emit()
	var up := func() -> void:
		_fire_charge_ring.active = false
		fire_released.emit()
	fire_btn.button_down.connect(down)
	fire_btn.button_up.connect(up)
	_bind_touch(fire_btn, down, up, true)  # slide the firing thumb to fine-tune the aim


func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.visible = false
	add_child(_result_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.015, 0.035, 0.72)
	_result_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	_result_card = PanelContainer.new()
	_result_card.custom_minimum_size = Vector2(460, 0)
	_result_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.045, 0.09, 0.96), GOLD_BRIGHT, 3, 14, 34, 28))
	center.add_child(_result_card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	_result_card.add_child(vb)

	_result_title = Label.new()
	_result_title.text = "VICTORY"
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 46)
	_result_title.add_theme_color_override("font_color", GOLD_BRIGHT)
	_result_title.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.01, 0.95))
	_result_title.add_theme_constant_override("outline_size", 5)
	vb.add_child(_result_title)

	_result_sub = Label.new()
	_result_sub.text = "Champion of Kurukshetra"
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.add_theme_font_size_override("font_size", 18)
	_result_sub.add_theme_color_override("font_color", IVORY)
	vb.add_child(_result_sub)

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hb.add_theme_constant_override("separation", 16)
	vb.add_child(btn_hb)

	var rematch_btn := Button.new()
	rematch_btn.text = "REMATCH"
	rematch_btn.custom_minimum_size = Vector2(170, 44)
	rematch_btn.focus_mode = Control.FOCUS_NONE
	rematch_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.12, 0.05, 0.96), GOLD_BRIGHT, 2, 8, 12, 6))
	rematch_btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	rematch_btn.pressed.connect(func() -> void:
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_narrator"):
			am.call("play_narrator", "rematch")
		rematch_requested.emit()
	)
	btn_hb.add_child(rematch_btn)

	var menu_btn := Button.new()
	menu_btn.text = "RETURN TO MENU"
	menu_btn.custom_minimum_size = Vector2(180, 44)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.07, 0.08, 0.14, 0.96), GOLD, 2, 8, 12, 6))
	menu_btn.add_theme_color_override("font_color", IVORY)
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	btn_hb.add_child(menu_btn)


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
	_p_name_lbl.text = p_name
	_o_name_lbl.text = o_name

	var p_tex := _load_texture_safe("res://assets/icons/portrait_%s.png" % player_char_id)
	_p_portrait.portrait_tex = p_tex
	_p_portrait.queue_redraw()
	_p_fallback_lbl.text = "" if p_tex != null else p_name.substr(0, 1).to_upper()

	var o_tex := _load_texture_safe("res://assets/icons/portrait_%s.png" % opponent_char_id)
	_o_portrait.portrait_tex = o_tex
	_o_portrait.queue_redraw()
	_o_fallback_lbl.text = "" if o_tex != null else o_name.substr(0, 1).to_upper()

	_equipped_astras.clear()
	for i in range(5):
		var a_id := str(astra_ids[i]) if i < astra_ids.size() else "agneyastra"
		_equipped_astras.append(a_id)
		var slot: Dictionary = _astra_slots[i]
		var tex := _load_texture_safe("res://assets/icons/astra_%s.png" % a_id)
		(slot["icon"] as TextureRect).texture = tex
		(slot["fallback"] as Label).text = "" if tex != null else a_id.substr(0, 2).to_upper()
		(slot["cd_overlay"] as _RadialCooldownOverlay).ratio = 0.0
		(slot["cd_overlay"] as _RadialCooldownOverlay).queue_redraw()
		(slot["cd_lbl"] as Label).text = ""


func update_player_stats(hp: float, max_hp: float, energy: float, max_energy: float, quiver: int, _max_quiver: int = 12) -> void:
	_p_hp_bar.max_value = maxf(max_hp, 1.0)
	_p_hp_bar.value = clampf(hp, 0.0, max_hp)
	_p_hp_text.text = "%d / %d" % [int(ceil(maxf(hp, 0.0))), int(round(max_hp))]
	_p_en_bar.max_value = maxf(max_energy, 1.0)
	_p_en_bar.value = clampf(energy, 0.0, max_energy)
	_quiver_lbl.text = "x %d" % maxi(quiver, 0)


func update_opponent_stats(hp: float, max_hp: float, energy: float, max_energy: float) -> void:
	_o_hp_bar.max_value = maxf(max_hp, 1.0)
	_o_hp_bar.value = clampf(hp, 0.0, max_hp)
	_o_hp_text.text = "%d / %d" % [int(ceil(maxf(hp, 0.0))), int(round(max_hp))]
	_o_en_bar.max_value = maxf(max_energy, 1.0)
	_o_en_bar.value = clampf(energy, 0.0, max_energy)


func update_timer(seconds_left: float) -> void:
	var secs := maxi(int(ceil(seconds_left)), 0)
	var m := secs / 60
	var s := secs % 60
	_timer_lbl.text = "%02d:%02d" % [m, s]
	var urgent := secs <= 30
	_timer_frame.alert_mode = urgent
	_timer_frame.queue_redraw()
	_timer_lbl.add_theme_color_override("font_color", CRIMSON.lightened(0.25) if urgent else GOLD_BRIGHT)


func update_astra_cooldown(slot_index: int, remaining: float, total: float) -> void:
	if slot_index < 0 or slot_index >= _astra_slots.size():
		return
	var slot: Dictionary = _astra_slots[slot_index]
	var cd_ov := slot["cd_overlay"] as _RadialCooldownOverlay
	var cd_lbl := slot["cd_lbl"] as Label
	if remaining <= 0.05 or total <= 0.0:
		cd_ov.ratio = 0.0
		cd_lbl.text = ""
	else:
		cd_ov.ratio = clampf(remaining / total, 0.0, 1.0)
		cd_lbl.text = "%.1f" % remaining if remaining < 2.0 else "%d" % int(ceil(remaining))
	cd_ov.queue_redraw()


func update_astra_cooldowns(cooldowns: Array) -> void:
	for i in range(mini(cooldowns.size(), _astra_slots.size())):
		var entry: Variant = cooldowns[i]
		if entry is Dictionary:
			update_astra_cooldown(i, float(entry.get("remaining", 0.0)), float(entry.get("total", 1.0)))
		elif entry is float or entry is int:
			update_astra_cooldown(i, float(entry), maxf(float(entry), 1.0))


func set_reload_cooldown(remaining: float, total: float) -> void:
	if remaining <= 0.05 or total <= 0.0:
		_reload_cd_overlay.ratio = 0.0
		_reload_cd_lbl.text = ""
	else:
		_reload_cd_overlay.ratio = clampf(remaining / total, 0.0, 1.0)
		_reload_cd_lbl.text = "%.1f" % remaining
	_reload_cd_overlay.queue_redraw()


func set_player_level(level: int) -> void:
	_p_level_lbl.text = str(level)


func set_opponent_level(level: int) -> void:
	_o_level_lbl.text = str(level)


func show_astra_callout(caster_name: String, astra_name: String, accent_color: Color = Color(0.965, 0.835, 0.482)) -> void:
	_callout_lbl.text = "%s: %s!" % [caster_name, astra_name]
	_callout_lbl.add_theme_color_override("font_color", accent_color.lightened(0.25))
	_callout_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.04, 0.08, 0.90), accent_color, 2, 10, 26, 8))
	_callout_panel.visible = true
	if _callout_tween != null and _callout_tween.is_valid():
		_callout_tween.kill()
	_callout_panel.modulate.a = 0.0
	_callout_panel.scale = Vector2(0.88, 0.88)
	_callout_tween = create_tween()
	_callout_tween.set_parallel(true)
	_callout_tween.tween_property(_callout_panel, "modulate:a", 1.0, 0.16)
	_callout_tween.tween_property(_callout_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_callout_tween.chain().tween_interval(1.45)
	_callout_tween.chain().tween_property(_callout_panel, "modulate:a", 0.0, 0.35)
	_callout_tween.chain().tween_callback(func() -> void: _callout_panel.visible = false)


func show_match_result(is_victory: bool, winner_name: String, subtitle: String = "") -> void:
	_result_overlay.visible = true
	_result_overlay.move_to_front()
	if _reticle != null:
		_reticle.visible = false
	if winner_name == "Draw":
		_result_title.text = "DRAW"
		_result_title.add_theme_color_override("font_color", IVORY)
		_result_sub.text = subtitle
	elif is_victory:
		_result_title.text = "VICTORY"
		_result_title.add_theme_color_override("font_color", GOLD_BRIGHT)
		_result_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.055, 0.095, 0.96), GOLD_BRIGHT, 3, 14, 34, 28))
		_result_sub.text = subtitle if subtitle != "" else "%s triumphs upon Kurukshetra!" % winner_name
	else:
		_result_title.text = "DEFEAT"
		_result_title.add_theme_color_override("font_color", CRIMSON.lightened(0.2))
		_result_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.035, 0.045, 0.96), CRIMSON, 3, 14, 34, 28))
		_result_sub.text = subtitle if subtitle != "" else "%s claims victory in this duel." % winner_name


func hide_match_result() -> void:
	_result_overlay.visible = false
	if _reticle != null:
		_reticle.visible = true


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


## Swap the archery controls for the mace duel's. `specs`: [id, label, offset from the
## bottom-right corner to the button centre, diameter, border colour, on_down, on_up].
func set_melee_mode(specs: Array, help: String) -> void:
	_astra_bar.visible = false
	_bow_cluster.visible = false
	_reticle.queue_free()
	_reticle = null
	_pause_help.text = help
	for s in specs:
		var d: float = s[3]
		var at: Vector2 = s[2]
		var b := Button.new()
		b.text = s[1]
		b.focus_mode = Control.FOCUS_NONE
		b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		b.offset_left = -at.x - d * 0.5
		b.offset_right = -at.x + d * 0.5
		b.offset_top = -at.y - d * 0.5
		b.offset_bottom = -at.y + d * 0.5
		var col: Color = s[4]
		for st in [["normal", 0.16, 0.86], ["hover", 0.2, 0.9], ["pressed", 0.42, 0.96], ["disabled", 0.05, 0.7]]:
			b.add_theme_stylebox_override(st[0], _make_panel_style(Color(col.r * st[1], col.g * st[1], col.b * st[1], st[2]), col if st[0] != "disabled" else col.darkened(0.55), 3, int(d * 0.5), 4, 4))
		b.add_theme_color_override("font_color", IVORY)
		b.add_theme_font_size_override("font_size", 17 if d > 100.0 else 13)
		var ring := _HoldChargeRing.new()
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ring)
		var down: Callable = s[5]
		var up: Callable = s[6]
		b.button_down.connect(down)
		if up.is_valid():
			b.button_up.connect(up)
		_bind_touch(b, down, up)
		# The special is worth seeing on every platform; the rest are touch only.
		if s[0] == "special":
			add_child(b)
			move_child(b, 1)
		else:
			_mobile_controls.add_child(b)
		_melee_buttons[s[0]] = {"button": b, "ring": ring}


## ratio 1 = ready.
func set_melee_ready(id: String, ratio: float) -> void:
	var e: Dictionary = _melee_buttons[id]
	var ring: _HoldChargeRing = e["ring"]
	if absf(ring.charge - ratio) > 0.004 or (ratio >= 1.0) != (ring.charge >= 1.0):
		ring.charge = ratio
		ring.queue_redraw()
		(e["button"] as Button).modulate.a = 1.0 if ratio >= 1.0 else 0.62


func set_mobile_controls_visible(visible_flag: bool) -> void:
	if _mobile_controls != null:
		_mobile_controls.visible = visible_flag


## Buttons only understand the mouse, and only one finger can emulate it, so
## combat buttons listen for real touches to allow moving, aiming and firing together.
func _bind_touch(btn: Button, on_down: Callable, on_up: Callable = Callable(), drag_aims: bool = false) -> void:
	btn.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed:
				_button_touches[event.index] = {"up": on_up, "aim": drag_aims}
				on_down.call()
			btn.accept_event()
	)


func _input(event: InputEvent) -> void:
	# Releases and drags are tracked globally: the finger may have slid off the button.
	if event is InputEventScreenTouch and not event.pressed and _button_touches.has(event.index):
		var t: Dictionary = _button_touches[event.index]
		_button_touches.erase(event.index)
		if (t["up"] as Callable).is_valid():
			(t["up"] as Callable).call()
	elif event is InputEventScreenDrag and _button_touches.has(event.index) and _button_touches[event.index]["aim"]:
		aim_dragged_2d.emit(event.relative)


func release_all_touches() -> void:
	for i in _button_touches.keys():
		var up: Callable = _button_touches[i]["up"]
		if up.is_valid():
			up.call()
	_button_touches.clear()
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
	_feedback_lbl.offset_left = -260.0
	_feedback_lbl.offset_right = 260.0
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
	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pause_btn.offset_left = 78.0
	pause_btn.offset_right = 122.0
	pause_btn.offset_top = SAFE_PAD_Y + 6.0
	pause_btn.offset_bottom = SAFE_PAD_Y + 50.0
	pause_btn.add_theme_stylebox_override("normal", _make_panel_style(OBSIDIAN, GOLD, 1, 8, 6, 4))
	pause_btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	_bind_touch(pause_btn, func() -> void: pause_pressed.emit())
	add_child(pause_btn)

	_pause_overlay = ColorRect.new()
	(_pause_overlay as ColorRect).color = Color(0.015, 0.015, 0.035, 0.74)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.045, 0.09, 0.97), GOLD_BRIGHT, 3, 14, 40, 28))
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	vb.add_child(title)
	var help := Label.new()
	_pause_help = help
	help.text = "Mouse  aim        Left button / Space  hold to draw, release to loose\nW A S D  move        Q / Ctrl  dodge        Shift  jump\n1 - 5  astras        R  reload / ultimate        Esc  pause"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 15)
	help.add_theme_color_override("font_color", IVORY)
	vb.add_child(help)
	for d in [["RESUME", pause_pressed], ["RETURN TO MENU", menu_requested]]:
		var b := Button.new()
		b.text = d[0]
		b.custom_minimum_size = Vector2(240, 46)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", _make_panel_style(Color(0.16, 0.11, 0.05, 0.96), GOLD_BRIGHT, 2, 8, 12, 6))
		b.add_theme_color_override("font_color", GOLD_BRIGHT)
		var sig: Signal = d[1]
		b.pressed.connect(func() -> void: sig.emit())
		vb.add_child(b)


func set_paused(paused: bool) -> void:
	_pause_overlay.visible = paused
	if _reticle != null:
		_reticle.visible = not paused and not _result_overlay.visible


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _make_bar_bg(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.847, 0.663, 0.267, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	return sb


func _make_bar_fill(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(3)
	return sb


func _make_panel_style(bg: Color, border: Color, border_w: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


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
