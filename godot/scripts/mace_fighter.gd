class_name MaceFighter
extends Node3D
## One mace duellist: movement, stamina, rage, attacks, guard and the AI that can drive them.
## The duel is always locked on, so "forward" is towards the opponent. All rules live here;
## MaceRig only shows them.

signal struck(victim: MaceFighter, attacker: MaceFighter, amount: float, kind: String, at: Vector3)
signal guarded(victim: MaceFighter, attacker: MaceFighter, parry: bool, at: Vector3)
signal guard_broken(victim: MaceFighter)
signal evaded(victim: MaceFighter)
signal slammed(who: MaceFighter, at: Vector3, radius: float)
signal special_used(who: MaceFighter)
signal swung(who: MaceFighter, weight: float)
signal defeated(who: MaceFighter)
signal stepped(who: MaceFighter)
signal dodged(who: MaceFighter)

const ARENA_RADIUS := 15.0
const REACH := 1.6  # attacks step in to this distance
const MAX_STAMINA := 100.0
const DODGE_TIME := 0.46
const DODGE_SPEED := 8.6
const PARRY_WINDOW := 0.18
const LEAP_COOLDOWN := 4.5
const VAJRA_TIME := 7.0
## Times in seconds at tempo 1. hit: contact, next: earliest follow-up, end: control returns.
## step: how far it closes in, push: knockback m/s, stun: victim's reaction, guard: stamina a block costs.
const MOVES := {
	"light1": {"hit": 0.24, "next": 0.40, "end": 0.56, "dmg": 58.0, "cost": 11.0, "range": 2.35, "step": 1.5, "push": 2.0, "stun": 0.42, "guard": 15.0, "stop": 0.06, "side": 1},
	"light2": {"hit": 0.24, "next": 0.42, "end": 0.58, "dmg": 60.0, "cost": 12.0, "range": 2.35, "step": 1.4, "push": 2.2, "stun": 0.46, "guard": 16.0, "stop": 0.07, "side": -1},
	"light3": {"hit": 0.34, "next": 0.80, "end": 0.80, "dmg": 98.0, "cost": 16.0, "range": 2.4, "step": 1.7, "push": 7.5, "stun": 0.62, "guard": 28.0, "stop": 0.10, "side": 1},
	"heavy": {"hit": 0.56, "next": 1.08, "end": 1.08, "dmg": 150.0, "cost": 26.0, "range": 2.5, "step": 2.2, "push": 8.0, "stun": 0.85, "guard": 62.0, "stop": 0.13, "side": 1, "armor": true},
	"leap": {"hit": 0.66, "next": 1.18, "end": 1.18, "dmg": 120.0, "cost": 24.0, "range": 2.9, "step": 8.5, "push": 6.0, "stun": 0.75, "guard": 42.0, "stop": 0.10, "side": 1, "armor": true},
	"quake": {"hit": 0.92, "next": 1.5, "end": 1.5, "dmg": 230.0, "cost": 0.0, "range": 6.5, "step": 0.6, "push": 10.0, "stun": 1.1, "guard": 100.0, "stop": 0.16, "side": 1, "armor": true},
	"vajra": {"hit": 0.55, "next": 0.95, "end": 0.95, "dmg": 0.0, "cost": 0.0, "range": 0.0, "step": 0.0, "push": 0.0, "stun": 0.0, "guard": 0.0, "stop": 0.0, "side": 1, "armor": true},
}

var id := "bhima"
var display_name := "Bhima"
var is_player := false
var is_ai := false
var ai_skill := 0.5
var opponent: MaceFighter = null
var rig: MaceRig = null
var match_active := false
var is_dead := false
var yields := false  # beaten, he staggers but lives

var max_hp := 1000.0
var hp := 1000.0
var stamina := MAX_STAMINA
var rage := 0.0
var power := 1.0
var tempo := 1.0
var move_speed := 5.6
var special := "quake"
var special_name := ""
var vajra_left := 0.0
var leap_cooldown := 0.0
var stats := {"swings": 0, "hits": 0, "parries": 0, "evades": 0, "damage": 0.0, "best_combo": 0}

## free, attack, dodge, hit, stagger
var state := "free"
var state_time := 0.0
var move_name := ""
var blocking := false
var velocity := Vector3.ZERO

var _wish := Vector2.ZERO  # x right, y forward, from whoever is in control
var _block_held := false
var _block_time := 9.0
var _landed := false
var _state_len := 0.0
var _buffer := ""
var _buffer_time := 0.0
var _freeze := 0.0
var _regen_wait := 0.0
var _dodge := Vector3.ZERO
var _leap_from := Vector3.ZERO
var _combo := 0
var _combo_timer := 0.0
var _exhausted := false
var _stride := 0.0
var _trail: MeshInstance3D = null
var _trail_points: Array = []


func configure(hero: String, data: Dictionary, player: bool, skill := 0.5) -> void:
	id = hero
	display_name = data["name"]
	max_hp = data["max_hp"]
	hp = max_hp
	power = data["power"]
	tempo = data["tempo"]
	move_speed = data["move_speed"]
	special = data["special"]
	special_name = data["special_name"]
	is_player = player
	is_ai = not player
	ai_skill = skill


func _ready() -> void:
	rig = MaceRig.new()
	add_child(rig)
	rig.setup(id)
	rig.scale = Vector3.ONE * (1.06 if id == "bhima" else 1.03)
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	_trail.material_override = m
	add_child(_trail)


# --- Controls -----------------------------------------------------------------

func set_move(v: Vector2) -> void:
	_wish = v.limit_length(1.0)


func set_block(held: bool) -> void:
	_block_held = held


## light, heavy, leap, dodge, special. Pressed slightly early, it still comes out.
func press(action: String) -> void:
	_buffer = action
	_buffer_time = 0.28


## Arena code shared with the archery duel lets go of everything through this.
func set_fire_held(_held: bool) -> void:
	_block_held = false
	_wish = Vector2.ZERO


func can_special() -> bool:
	return rage >= 100.0


# --- Simulation ---------------------------------------------------------------

func to_opponent() -> Vector3:
	var d := opponent.global_position - global_position if opponent else Vector3.FORWARD
	d.y = 0.0
	return d


func distance() -> float:
	return to_opponent().length()


func _physics_process(delta: float) -> void:
	if opponent == null or rig == null:
		return
	if _freeze > 0.0:  # hit-stop: the blow bites before the world moves on
		_freeze -= delta
		return
	if is_ai and match_active and not is_dead:
		_think(delta)
	state_time += delta
	_buffer_time -= delta
	_block_time += delta
	leap_cooldown = maxf(0.0, leap_cooldown - delta)
	_combo_timer -= delta
	if _combo_timer <= 0.0:
		_combo = 0
	if vajra_left > 0.0:
		vajra_left = maxf(0.0, vajra_left - delta)
	_regen_wait -= delta
	if _regen_wait <= 0.0 and state != "attack":
		stamina = minf(MAX_STAMINA, stamina + delta * (14.0 if blocking else 30.0))
		if stamina > 35.0:
			_exhausted = false

	var can_act := match_active and not is_dead
	if can_act and state != "free" and _state_done():
		_enter("free")
	if can_act:
		_try_buffer()
	var was := blocking
	blocking = can_act and state == "free" and _block_held and not _exhausted
	if blocking and not was:
		_block_time = 0.0

	_move(delta)
	if state == "free":
		_stride += velocity.length() * delta
		if _stride > 1.45:
			_stride = 0.0
			stepped.emit(self)
	_update_attack()
	var local := global_transform.basis.inverse() * velocity
	rig.aura = vajra_left > 0.0
	rig.advance(delta, local if state == "free" else Vector3.ZERO, blocking, to_opponent().normalized())
	_update_trail()


func _state_done() -> bool:
	return state_time >= _state_len


func _enter(s: String, length := 0.0) -> void:
	state = s
	state_time = 0.0
	_state_len = length


func _try_buffer() -> void:
	if _buffer.is_empty() or _buffer_time <= 0.0:
		_buffer = ""
		return
	var chaining := false
	if state == "attack":
		var m: Dictionary = MOVES[move_name]
		chaining = state_time >= m["next"] / tempo and _landed
		# A dodge may cancel the recovery of a finished swing.
		if not chaining and not (_buffer == "dodge" and _landed and state_time > (m["hit"] + 0.14) / tempo):
			return
	elif state != "free":
		return
	var want := _buffer
	match want:
		"light":
			var n := "light1"
			if chaining and move_name == "light1":
				n = "light2"
			elif chaining and move_name == "light2":
				n = "light3"
			_attack(n)
		"heavy":
			_attack("heavy")
		"leap":
			if leap_cooldown <= 0.0 and _attack("leap"):
				leap_cooldown = LEAP_COOLDOWN
				_leap_from = global_position
		"dodge":
			_start_dodge()
		"special":
			if can_special():
				rage = 0.0
				_attack(special)
				special_used.emit(self)
	_buffer = ""


func _spend(cost: float) -> bool:
	if stamina < cost * 0.5 or _exhausted:
		return false
	stamina = maxf(0.0, stamina - cost)
	_regen_wait = 0.45
	if stamina <= 0.0:
		_exhausted = true
	return true


func _attack(n: String) -> bool:
	var m: Dictionary = MOVES[n]
	if not _spend(m["cost"]):
		return false
	move_name = n
	_landed = false
	_enter("attack", m["end"] / tempo)
	rig.act(n, tempo)
	if n != "vajra":
		stats["swings"] += 1
	return true


func _start_dodge() -> void:
	if not _spend(20.0):
		return
	var v := _wish if _wish.length() > 0.2 else Vector2(0, -1)
	_dodge = (global_transform.basis * Vector3(v.x, 0, -v.y)).normalized()
	_enter("dodge", DODGE_TIME)
	dodged.emit(self)
	rig.dodge_dir(Vector3(v.x, 0, -v.y))


func is_invulnerable() -> bool:
	return state == "dodge" and state_time < 0.34 or move_name == "leap" and state == "attack" and state_time > 0.2 and state_time < 0.5


func _move(delta: float) -> void:
	var to := to_opponent()
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	var y := 0.0
	if not is_dead and match_active and dist > 0.05 and state != "stagger":
		var turn := 5.0 if state == "attack" and _landed else 14.0
		var want := Basis.looking_at(dir, Vector3.UP)
		global_transform.basis = global_transform.basis.orthonormalized().slerp(want, 1.0 - exp(-turn * delta)).orthonormalized()
	match state:
		"free":
			var speed := move_speed * (0.42 if blocking else (0.75 if _wish.y < -0.3 else 1.0))
			if not match_active or is_dead:
				speed = 0.0
			var right := dir.cross(Vector3.UP)
			velocity = velocity.move_toward((right * _wish.x + dir * _wish.y) * speed, 34.0 * delta)
		"attack":
			var m: Dictionary = MOVES[move_name]
			var hit_at: float = m["hit"] / tempo
			if move_name == "leap":
				var t0 := 0.16 / tempo
				if state_time > t0 and state_time < hit_at:
					velocity = dir * clampf((dist - REACH) / maxf(hit_at - state_time, delta), 0.0, m["step"] / (hit_at - t0))
					y = sin(PI * (state_time - t0) / (hit_at - t0)) * 0.85
				else:
					velocity = Vector3.ZERO
			elif state_time < hit_at:
				velocity = dir * clampf((dist - REACH) / maxf(hit_at - state_time, delta), 0.0, m["step"] / hit_at)
			else:
				velocity = velocity.move_toward(Vector3.ZERO, 30.0 * delta)
		"dodge":
			velocity = _dodge * DODGE_SPEED * (1.0 - smoothstep(0.55, 1.0, state_time / DODGE_TIME))
		_:
			velocity = velocity.move_toward(Vector3.ZERO, 14.0 * delta)
	var p := global_position + velocity * delta
	# Two bodies cannot share a spot.
	var gap := p - opponent.global_position
	gap.y = 0.0
	if gap.length() < 1.15 and not opponent.is_dead and y < 0.6:
		p = opponent.global_position + (gap.normalized() if gap.length() > 0.01 else -dir) * 1.15
	var flat := Vector2(p.x, p.z).limit_length(ARENA_RADIUS)
	global_position = Vector3(flat.x, y, flat.y)


func _update_attack() -> void:
	if state != "attack" or _landed:
		return
	var m: Dictionary = MOVES[move_name]
	var hit_at: float = m["hit"] / tempo
	if state_time > hit_at - 0.12 and state_time - 1.0 / 60.0 <= hit_at - 0.12 and move_name != "vajra":
		swung.emit(self, m["dmg"] / 100.0)
	if state_time < hit_at:
		return
	_landed = true
	var at := rig.mace_head()
	if move_name == "vajra":
		vajra_left = VAJRA_TIME
		return
	if move_name in ["heavy", "leap", "quake"]:
		slammed.emit(self, Vector3(at.x, 0.0, at.z), 6.5 if move_name == "quake" else 2.0)
	var to := to_opponent()
	var facing := -global_transform.basis.z
	if opponent.is_dead or to.length() > m["range"] or (move_name != "quake" and facing.dot(to.normalized()) < 0.35):
		return
	opponent.receive(self, move_name)


## Resolve an incoming blow.
func receive(from: MaceFighter, n: String) -> void:
	var m: Dictionary = MOVES[n]
	var at := global_position + Vector3(0, 0.75 if n == "light2" else 1.25, 0) + (from.global_position - global_position).normalized() * 0.45
	if is_invulnerable():
		stats["evades"] += 1
		rage = minf(100.0, rage + 10.0)
		stamina = minf(MAX_STAMINA, stamina + 15.0)
		evaded.emit(self)
		return
	var away := (global_position - from.global_position)
	away.y = 0.0
	away = away.normalized()
	if blocking:
		if _block_time <= PARRY_WINDOW and n != "quake":
			stats["parries"] += 1
			rage = minf(100.0, rage + 18.0)
			stamina = minf(MAX_STAMINA, stamina + 20.0)
			rig.act("parry")
			from.stagger(1.0)
			_stop_both(from, 0.14)
			guarded.emit(self, from, true, at)
			return
		stamina -= m["guard"]
		_regen_wait = 0.7
		velocity = away * m["push"] * 0.5
		_stop_both(from, m["stop"] * 0.7)
		_lose(from, m["dmg"] * from.power * 0.12, n, at, true)
		if is_dead:
			return
		if stamina <= 0.0:
			stamina = 0.0
			_exhausted = true
			stagger(1.1)
			guard_broken.emit(self)
		else:
			rig.act("block_hit")
			guarded.emit(self, from, false, at)
		return
	var dmg: float = m["dmg"] * from.power
	var kind := "hit"
	if state == "stagger":
		dmg *= 1.35
		kind = "punish"
	var thigh := vajra_left > 0.0 and n == "light2"
	if thigh:  # the one place Gandhari's blessing never reached
		dmg *= 2.4
		vajra_left = 0.0
		kind = "thigh"
	elif vajra_left > 0.0:
		dmg *= 0.3
		kind = "vajra"
	_stop_both(from, m["stop"] * (1.5 if thigh else 1.0))
	_lose(from, dmg, kind, at, false)
	if is_dead:
		velocity = away * m["push"] * 0.6
		return
	if thigh:
		stagger(1.3)
	elif kind != "vajra" and not (state == "attack" and MOVES[move_name].get("armor", false) and state_time > 0.15 and n.begins_with("light")):
		if n in ["heavy", "leap", "quake"]:
			stagger(m["stun"])
		else:
			_enter("hit", m["stun"])
			blocking = false
			rig.act("m_hit_l" if m["side"] > 0 else "m_hit_r")
		velocity = away * m["push"]


func _lose(from: MaceFighter, amount: float, kind: String, at: Vector3, chip: bool) -> void:
	hp = maxf(1.0 if chip else 0.0, hp - amount)  # blocked blows never kill
	rage = minf(100.0, rage + amount / 9.0)
	from.rage = minf(100.0, from.rage + amount / 11.0)
	from.stats["damage"] += amount
	if not chip:
		from.stats["hits"] += 1
		from._combo += 1
		from._combo_timer = 1.6
		from.stats["best_combo"] = maxi(from.stats["best_combo"], from._combo)
		rig.flash()
		struck.emit(self, from, amount, kind, at)
	if hp <= 0.0 and not is_dead:
		is_dead = true
		blocking = false
		vajra_left = 0.0
		_enter("dead", 1e9)
		rig.set_state("stun" if yields else "death")
		if not yields:
			rig.drop_mace()
		defeated.emit(self)


func stagger(seconds: float) -> void:
	_enter("stagger", seconds)
	blocking = false
	rig.act("stagger", 1.1 / maxf(seconds, 0.3))


func _stop_both(other: MaceFighter, t: float) -> void:
	_freeze = maxf(_freeze, t)
	other._freeze = maxf(other._freeze, t)


func celebrate() -> void:
	if not is_dead:
		_enter("free")
		rig.set_state("victory")


func combo() -> int:
	return _combo


func _update_trail() -> void:
	var hot: bool = state == "attack" and move_name != "vajra" and state_time > MOVES[move_name]["hit"] / tempo - 0.16 and state_time < MOVES[move_name]["hit"] / tempo + 0.12
	if hot:
		var x := rig.mace.global_transform
		_trail_points.append([x * Vector3(0, rig.head_height + 0.16, 0), x * Vector3(0, rig.head_height - 0.2, 0)])
	if _trail_points.size() > (11 if hot else 0):
		_trail_points.pop_front()
	var im := _trail.mesh as ImmediateMesh
	im.clear_surfaces()
	var n := _trail_points.size()
	if n < 2:
		return
	_trail.global_transform = Transform3D.IDENTITY
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var f := float(i) / float(n - 1)
		var c := Color(1.0, 0.72, 0.32) if id == "bhima" else Color(0.72, 0.5, 1.0)
		im.surface_set_color(Color(c.r, c.g, c.b, 0.5 * f * f))
		im.surface_add_vertex(_trail_points[i][0])
		im.surface_set_color(Color(c.r, c.g, c.b, 0.12 * f * f))
		im.surface_add_vertex(_trail_points[i][1])
	im.surface_end()


# --- AI -----------------------------------------------------------------------

var _ai_wait := 0.6
var _ai_strafe := 1.0
var _ai_strafe_time := 0.0
var _ai_block := 0.0
var _ai_seen := 0.0
var _ai_string := 0
var _ai_reacted := false


## Skill 0 is a sparring partner, 1 reads you well. It obeys the same stamina, timing and
## reach as the player and never sees a swing before `reaction` seconds have passed.
func _think(delta: float) -> void:
	var d := distance()
	_ai_wait -= delta
	_ai_block -= delta
	_ai_strafe_time -= delta
	if _ai_strafe_time <= 0.0:
		_ai_strafe = [-1.0, 1.0, 0.0, 1.0, -1.0][randi() % 5]
		_ai_strafe_time = randf_range(0.7, 1.8)
	# Defence: notice a swing late, then maybe answer it.
	var threat: bool = opponent.state == "attack" and not opponent._landed and opponent.move_name != "vajra" and d < (7.0 if opponent.move_name in ["quake", "leap"] else 3.4)
	if threat:
		_ai_seen += delta
	else:
		_ai_seen = 0.0
		_ai_reacted = false
	if threat and not _ai_reacted and state == "free" and _ai_seen > lerpf(0.30, 0.13, ai_skill) * randf_range(0.9, 1.25):
		_ai_reacted = true
		var r := randf()
		var guard := lerpf(0.22, 0.62, ai_skill)
		if opponent.move_name in ["heavy", "quake", "leap"]:
			if r < guard + 0.1:
				set_move(Vector2(_ai_strafe if _ai_strafe != 0.0 else 1.0, -0.5))
				press("dodge")
		elif r < guard:
			_ai_block = randf_range(0.35, 0.8)
		elif r < guard + 0.12:
			press("dodge")
	set_block(_ai_block > 0.0)
	if _ai_block > 0.0:
		set_move(Vector2(_ai_strafe * 0.5, 0.0))
		return
	# Offence.
	if can_special() and state == "free" and (d < 5.0 if special == "quake" else d < 9.0) and randf() < delta * 1.6:
		press("special")
		return
	var opening: bool = opponent.state == "stagger" or opponent.state == "attack" and opponent._landed and opponent.move_name in ["heavy", "leap", "quake"]
	if state == "attack":
		if _ai_string > 0 and _landed and _buffer.is_empty() and state_time > MOVES[move_name]["next"] / tempo - 0.1:
			press("light")
			_ai_string -= 1
		return
	if state != "free":
		return
	var pressing := _ai_wait <= 0.0 or opening and randf() < delta * lerpf(2.0, 9.0, ai_skill)
	if pressing and stamina > 25.0:
		if d < 2.9:
			var r := randf()
			if opponent.blocking and r < 0.45 or r < 0.16:
				press("heavy")
			else:
				press("light")
				_ai_string = 2 if randf() < lerpf(0.3, 0.75, ai_skill) else randi() % 2
			_ai_wait = randf_range(0.7, 1.6) * lerpf(1.5, 0.75, ai_skill) + 0.3 * _ai_string
			return
		if d > 4.0 and d < 9.0 and leap_cooldown <= 0.0 and randf() < delta * 0.7:
			press("leap")
			_ai_wait = 1.4
			return
		set_move(Vector2(_ai_strafe * 0.3, 1.0))
	else:  # circle at the edge of reach until it is time
		set_move(Vector2(_ai_strafe * 0.7, clampf((d - 3.4) * 0.8, -0.8, 1.0)))
