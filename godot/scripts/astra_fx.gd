class_name AstraFX
extends RefCounted
## What each astra looks like, in four moments:
##   charge()  while the hero gathers it      loose()   as it leaves the bow
##   dress()   on the projectile in flight    impact()  where it lands
## Everything is drawn from code: ribbons, discs, flames, funnels and small meshes with the fx_* shaders.
## Colours are in VFXSpawner.ASTRA_PALETTES, gestures in astra_gestures.gd.

const FIRE := Color(1.0, 0.34, 0.05)
const EMBER := Color(1.0, 0.82, 0.40)
const DUST := Color(0.55, 0.43, 0.30)
const GOLD := Color(1.0, 0.70, 0.22)
const PALE_GOLD := Color(1.0, 0.95, 0.70)
const RING := 0
const CHAKRA := 1
const LOTUS := 2
const SUN := 3
const RIPPLES := 4
const CRACKS := 5
const SPIRAL := 6
const GLOW := 7
const FLARE := 8
const MANDALA := 9

static var _shaders := {}
static var _meshes := {}


# ---------------------------------------------------------------------------
# Pieces
# ---------------------------------------------------------------------------

static func _mat(kind: String, params: Dictionary) -> ShaderMaterial:
	if not _shaders.has(kind):
		_shaders[kind] = load("res://shaders/fx_%s.gdshader" % kind)
	var m := ShaderMaterial.new()
	m.shader = _shaders[kind]
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _node(parent: Node, at: Vector3, life: float) -> Node3D:
	var n := Node3D.new()
	n.name = "AstraFX"
	parent.add_child(n)
	if n.is_inside_tree():
		n.global_position = at
		var tw := n.create_tween()
		tw.tween_interval(life)
		tw.tween_callback(n.queue_free)
	return n


static func _put(parent: Node3D, mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	i.position = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	return i


## Fades a piece in, holds it, fades it out. `age` runs 0 to 1 over the whole time.
static func _live_for(i: MeshInstance3D, secs: float, delay := 0.0, rise := 0.12, fall := 0.45, aged := false) -> MeshInstance3D:
	var m := i.material_override as ShaderMaterial
	m.set_shader_parameter("fade", 0.0)
	i.visible = delay <= 0.0
	var tw := i.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(i.show)
	tw.tween_method(func(t: float) -> void:
		m.set_shader_parameter("fade", smoothstep(0.0, rise, t) * (1.0 - smoothstep(1.0 - fall, 1.0, t)))
		if aged:
			m.set_shader_parameter("age", t), 0.0, 1.0, secs)
	tw.tween_callback(i.queue_free)
	return i


static func _grow(i: Node3D, from: Vector3, to: Vector3, secs: float, delay := 0.0) -> void:
	i.scale = from
	var tw := i.create_tween()
	tw.tween_property(i, "scale", to, secs).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _disc(parent: Node3D, kind: int, at: Vector3, radius: float, hot: Color, body: Color, facing := false, more := {}) -> MeshInstance3D:
	if not _meshes.has("flat"):
		var p := PlaneMesh.new()
		p.size = Vector2(2, 2)
		_meshes["flat"] = p
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_meshes["quad"] = q
	var params := {"kind": kind, "facing": facing, "hot": hot, "body": body}
	params.merge(more, true)
	var i := _put(parent, _meshes["quad" if facing else "flat"], _mat("disc", params), at)
	i.scale = Vector3.ONE * radius
	return i


## A ring of light racing outwards over the ground.
static func _wave(parent: Node3D, at: Vector3, radius: float, hot: Color, body: Color, secs := 0.55, delay := 0.0, facing := false) -> MeshInstance3D:
	var i := _disc(parent, RING, at, 0.2, hot, body, facing, {"density": 0.35})
	_live_for(i, secs, delay, 0.02, 0.75, true)
	_grow(i, Vector3.ONE * radius * 0.12, Vector3.ONE * radius, secs, delay)
	return i


static func _flame(parent: Node3D, at: Vector3, size: Vector2, hot := EMBER, body := FIRE, more := {}) -> MeshInstance3D:
	if not _meshes.has("card"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.center_offset = Vector3(0, 0.5, 0)
		_meshes["card"] = q
	var params := {"hot": hot, "body": body, "seed": randf() * 20.0}
	params.merge(more, true)
	var i := _put(parent, _meshes["card"], _mat("flame", params), at)
	i.scale = Vector3(size.x, size.y, size.x)
	i.extra_cull_margin = 1.0
	return i


## A tube with UV.y running up it. Radii at the foot, the middle and the top.
static func _funnel(parent: Node3D, r0: float, r1: float, r2: float, h: float, hot: Color, body: Color, more := {}) -> MeshInstance3D:
	var key := "tube %.2f %.2f %.2f %.2f" % [r0, r1, r2, h]
	if not _meshes.has(key):
		var profile := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			profile.append(Vector2(lerpf(lerpf(r0, r1, t), lerpf(r1, r2, t), t), h * t))
		_meshes[key] = lathe(profile, 24)
	var params := {"hot": hot, "body": body}
	params.merge(more, true)
	return _put(parent, _meshes[key], _mat("funnel", params))


static func lathe(profile: PackedVector2Array, sides := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in n:
		for s in sides + 1:
			var a := TAU * s / sides
			var slope := profile[mini(i + 1, n - 1)] - profile[maxi(i - 1, 0)]
			st.set_normal(Vector3(cos(a) * slope.y, -slope.x, sin(a) * slope.y).normalized())
			st.set_uv(Vector2(float(s) / sides, float(i) / (n - 1)))
			st.add_vertex(Vector3(cos(a) * profile[i].x, profile[i].y, sin(a) * profile[i].x))
	for i in n - 1:
		for s in sides:
			var k := i * (sides + 1) + s
			for q in [0, 1, sides + 1, 1, sides + 2, sides + 1]:
				st.add_index(k + q)
	return st.commit()


## Half width along a ribbon.
enum Taper { BOTH, TAIL, EVEN }


static func ribbon_mesh(lines: Array, width: float, taper: Taper) -> ArrayMesh:
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for line in lines:
		var pts: PackedVector3Array = line["points"]
		var w: float = width * float(line.get("width", 1.0))
		var n := pts.size()
		var base := v.size()
		for i in n:
			var t := float(i) / (n - 1)
			var dir := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var half := w
			if taper == Taper.BOTH:
				half *= sqrt(maxf(0.0, sin(PI * clampf(t, 0.02, 0.98))))
			elif taper == Taper.TAIL:
				half *= (1.0 - t * 0.9) * smoothstep(-0.02, 0.05, t)
			var along := lerpf(float(line.get("from", 0.0)), 1.0, t)
			for side in 2:
				v.append(pts[i])
				nm.append(dir)
				uv.append(Vector2(along, side))
				uv2.append(Vector2(half, 0))
			if i < n - 1:
				var k := base + i * 2
				idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _ribbon(parent: Node3D, pts: PackedVector3Array, width: float, hot: Color, body: Color, more := {}, taper := Taper.BOTH) -> MeshInstance3D:
	var params := {"hot": hot, "body": body}
	params.merge(more, true)
	var i := _put(parent, ribbon_mesh([{"points": pts}], width, taper), _mat("ribbon", params))
	i.extra_cull_margin = width + 0.5
	return i


## Draws a ribbon from its head to its tail over `secs`.
static func _draw_on(i: MeshInstance3D, secs: float, delay := 0.0) -> void:
	var m := i.material_override as ShaderMaterial
	m.set_shader_parameter("reach", 0.0)
	i.create_tween().tween_method(func(t: float) -> void: m.set_shader_parameter("reach", t), 0.0, 1.0, secs).set_delay(delay)


## A smooth bend from a to c, pulled towards b.
static func _bend(a: Vector3, b: Vector3, c: Vector3) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 17:
		var t := i / 16.0
		pts.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	return pts


static func _coil(r0: float, r1: float, h: float, turns: float, phase: float, y0 := 0.0, steps := 40) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		var a := phase + TAU * turns * t
		var r := lerpf(r0, r1, t)
		pts.append(Vector3(cos(a) * r, y0 + h * t, sin(a) * r))
	return pts


## The trail of a projectile: straight back along +Z.
static func trail(parent: Node3D, length: float, width: float, hot: Color, body: Color, more := {}) -> MeshInstance3D:
	var pts := PackedVector3Array()
	for i in 9:
		pts.append(Vector3(0, 0, -0.5 + (length + 0.5) * i / 8.0))
	return _ribbon(parent, pts, width, hot, body, more, Taper.TAIL)


static func _spiral_trail(parent: Node3D, length: float, radius: float, turns: float, phase: float, width: float, hot: Color, body: Color, more := {}) -> MeshInstance3D:
	var pts := PackedVector3Array()
	for i in 57:
		var t := i / 56.0
		var a := phase + TAU * turns * t
		pts.append(Vector3(cos(a), sin(a), 0) * radius * smoothstep(0.0, 0.2, t) + Vector3(0, 0, length * t))
	return _ribbon(parent, pts, width, hot, body, more, Taper.TAIL)


static func _jag(from: Vector3, to: Vector3, wild: float) -> PackedVector3Array:
	var n := clampi(int(from.distance_to(to) * 1.6), 6, 22)
	var dir := (to - from).normalized()
	var a := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := dir.cross(a)
	var pts := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var k := wild * minf(1.0, minf(t, 1.0 - t) * 5.0)
		pts.append(from.lerp(to, t) + a * randf_range(-k, k) + b * randf_range(-k, k))
	return pts


## A forked bolt of lightning that flickers `times` times. Points are in the parent's space.
static func _bolt(parent: Node3D, from: Vector3, to: Vector3, width: float, hot: Color, body: Color, times := 3, delay := 0.0, forks := 3, wild := 0.45) -> void:
	for k in times:
		var main := _jag(from, to, wild)
		var lines := [{"points": main}]
		for f in forks:
			var at := randi_range(1, main.size() - 3)
			var way := (to - from).normalized() * randf_range(0.10, 0.24) * from.distance_to(to)
			way += Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)) * way.length() * 0.9
			lines.append({"points": _jag(main[at], main[at] + way, wild * 0.6), "width": 0.45, "from": 0.3})
		var i := _put(parent, ribbon_mesh(lines, width, Taper.EVEN), _mat("ribbon", {"hot": hot, "body": body, "core": 0.55, "rag": 0.25, "gain": 1.7, "density": 0.3, "flow": 9.0}))
		i.extra_cull_margin = 1.0
		_live_for(i, 0.13, delay + k * 0.09, 0.05, 0.6)


## A burst of soft specks. Options: life, spread, dir, gravity, box, ring, mix (covers instead of glows), once, grow.
static func _specks(parent: Node3D, color: Color, amount: int, size: float, speed: Vector2, more := {}) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = more.get("life", 0.8)
	p.one_shot = more.get("once", true)
	p.explosiveness = more.get("burst", 0.9) if p.one_shot else 0.0
	p.lifetime_randomness = 0.4
	p.direction = more.get("dir", Vector3.UP)
	p.spread = more.get("spread", 180.0)
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = more.get("gravity", Vector3(0, -4, 0))
	p.damping_min = more.get("drag", 0.0)
	p.damping_max = p.damping_min
	p.local_coords = more.get("local", false)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.angle_max = 360.0
	if more.has("tangent"):
		p.tangential_accel_min = more["tangent"]
		p.tangential_accel_max = more["tangent"]
	if more.has("ring"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = more["ring"]
		p.emission_ring_inner_radius = float(more["ring"]) * 0.6
		p.emission_ring_height = more.get("tall", 0.2)
	elif more.has("ball"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = more["ball"]
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.15, 1.0))
	curve.add_point(Vector2(1, more.get("grow", 0.1)))
	curve.max_value = maxf(1.0, more.get("grow", 0.1))
	p.scale_amount_curve = curve
	var mesh: Mesh = more.get("mesh")
	if mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * size
		var covers: bool = more.get("mix", false)
		var m := VFXSpawner._make_spark_material(Color.WHITE, not covers)
		m.emission_enabled = false
		m.albedo_color = Color.WHITE
		if more.has("picture"):
			m.albedo_texture = more["picture"]
		q.material = m
		mesh = q
	p.mesh = mesh
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(more.get("to", color), 0.0))
	p.color_ramp = g
	parent.add_child(p)
	p.emitting = true
	return p


static func _dust(parent: Node3D, amount: int, size: float, speed: float, ring := 0.5) -> void:
	_specks(parent, Color(DUST, 0.55), amount, size, Vector2(speed * 0.4, speed), {"mix": true, "life": 1.1, "spread": 80.0, "gravity": Vector3(0, -0.8, 0), "grow": 2.0, "ring": ring, "drag": speed * 0.6})


static func _stones(parent: Node3D, amount: int, speed: float, color := Color(0.42, 0.32, 0.22), size := 0.13) -> void:
	var key := "chip %s %.2f" % [color.to_html(), size]
	if not _meshes.has(key):
		var chip := BoxMesh.new()
		chip.size = Vector3(1.0, 0.7, 0.85) * size
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		chip.material = m
		_meshes[key] = chip
	_specks(parent, Color.WHITE, amount, size, Vector2(speed * 0.4, speed), {"mesh": _meshes[key], "life": 1.0, "spread": 50.0, "gravity": Vector3(0, -15, 0), "grow": 0.9})


static func _light(parent: Node3D, color: Color, energy: float, reach: float, secs: float, at := Vector3.ZERO) -> void:
	VFXSpawner._spawn_light_flash(parent, color, energy, reach, secs, at)


## Glowing metal or ghostly light.
static func _spirit(hot: Color, body: Color, solid := 0.3, more := {}) -> ShaderMaterial:
	var params := {"hot": hot, "body": body, "solid": solid}
	params.merge(more, true)
	return _mat("spirit", params)


# ---------------------------------------------------------------------------
# Divine things. Weapons point along -Z like an arrow, or stand up along +Y.
# ---------------------------------------------------------------------------

static func _baked(key: String, parts: Array) -> ArrayMesh:
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in parts:
			st.append_from(p[0], 0, p[1])
		_meshes[key] = st.commit()
	return _meshes[key]


static func _at(pos: Vector3, euler := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(euler * PI / 180.0) * Basis.from_scale(size), pos)


## Shiva's trident, 2 m tall, prongs up.
static func trident() -> ArrayMesh:
	var shaft := lathe(PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.035, -0.92), Vector2(0.028, 0.2), Vector2(0.06, 0.26), Vector2(0.06, 0.32), Vector2(0.03, 0.36)]), 8)
	var blade := lathe(PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.075, 0.22), Vector2(0.05, 0.42), Vector2(0.0, 0.66)]), 8)
	var parts := [[shaft, _at(Vector3.ZERO)], [blade, _at(Vector3(0, 0.34, 0), Vector3.ZERO, Vector3(1, 1, 0.45))]]
	for s in [-1.0, 1.0]:
		# Outer prongs sweep out and back in.
		var bend := [Vector3(0, 0.34, 0), Vector3(0.20, 0.38, 0), Vector3(0.29, 0.52, 0), Vector3(0.27, 0.70, 0), Vector3(0.20, 0.90, 0)]
		for i in 4:
			var a: Vector3 = bend[i] * Vector3(s, 1, 1)
			var b: Vector3 = bend[i + 1] * Vector3(s, 1, 1)
			var thick := 0.036 if i < 3 else 0.034
			var bit := lathe(PackedVector2Array([Vector2(thick, 0.0), Vector2(thick if i < 3 else 0.0, a.distance_to(b) + 0.015)]), 8)
			parts.append([bit, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a)])
	return _baked("trident", parts)


## Indra's thunderbolt weapon: a grip between two closed claws, 1.3 m long, upright.
static func vajra() -> ArrayMesh:
	var parts := [[lathe(PackedVector2Array([Vector2(0.05, -0.16), Vector2(0.09, -0.10), Vector2(0.05, -0.05), Vector2(0.085, 0.0), Vector2(0.05, 0.05), Vector2(0.09, 0.10), Vector2(0.05, 0.16)]), 10), _at(Vector3.ZERO)]]
	for s in [1.0, -1.0]:
		var flip := Vector3(0, 0, 0 if s > 0 else 180)
		parts.append([lathe(PackedVector2Array([Vector2(0.04, 0.14), Vector2(0.055, 0.36), Vector2(0.0, 0.68)]), 8), _at(Vector3.ZERO, flip)])
		for k in 4:
			var pts := [Vector3(0.05, 0.16, 0), Vector3(0.19, 0.24, 0), Vector3(0.20, 0.38, 0), Vector3(0.05, 0.60, 0)]
			for i in 3:
				var a: Vector3 = pts[i].rotated(Vector3.UP, k * PI * 0.5)
				var b: Vector3 = pts[i + 1].rotated(Vector3.UP, k * PI * 0.5)
				var bit := lathe(PackedVector2Array([Vector2(0.034 - i * 0.006, 0.0), Vector2(0.028 - i * 0.010, a.distance_to(b) + 0.01)]), 6)
				parts.append([bit, _at(Vector3.ZERO, flip) * Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a)])
	return _baked("vajra", parts)


## Parashurama's axe, 1.8 m, upright.
static func axe() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A crescent: broad curved edge, hollowed towards the shaft.
	for z in [1.0, -1.0]:
		for i in 14:
			var q: Array[Vector3] = []
			for k in [i, i + 1]:
				var a := lerpf(-1.25, 1.25, k / 14.0)
				var inner := Vector3(0.03 + 0.10 * pow(absf(a), 1.5), 0.52 + sin(a) * 0.17 * (1.0 + absf(a) * 0.9), 0.035 * z)
				var edge := Vector3(0.06 + cos(a) * 0.46, 0.52 + sin(a) * 0.50, 0)
				q.append(inner)
				q.append(edge)
			st.set_normal(Vector3(0.35, 0.1, z).normalized())
			for k in [0, 1, 3, 0, 3, 2]:
				st.set_uv(Vector2(q[k].x, q[k].y))
				st.add_vertex(q[k])
	st.index()
	var spike := lathe(PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.0, 0.30)]), 6)
	return _baked("axe", [
		[lathe(PackedVector2Array([Vector2(0.0, -0.95), Vector2(0.035, -0.9), Vector2(0.028, 0.75), Vector2(0.05, 0.80), Vector2(0.0, 0.98)]), 8), _at(Vector3.ZERO)],
		[st.commit(), _at(Vector3.ZERO)],
		[spike, _at(Vector3(-0.02, 0.52, 0), Vector3(0, 0, 90))]])


## A long leaf-headed spear along -Z.
static func spear() -> ArrayMesh:
	var m := lathe(PackedVector2Array([Vector2(0.0, -1.1), Vector2(0.03, -1.0), Vector2(0.03, 0.35), Vector2(0.07, 0.42), Vector2(0.035, 0.50), Vector2(0.12, 0.72), Vector2(0.07, 1.0), Vector2(0.0, 1.35)]), 8)
	return _baked("spear", [[m, _at(Vector3.ZERO, Vector3(-90, 0, 0))]])


## A cobra swimming towards -Z, head at the origin.
static func serpent() -> ArrayMesh:
	if not _meshes.has("serpent"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 40
		const S := 10
		for i in N + 1:
			var t := float(i) / N
			var z := -0.35 + 4.4 * t
			var r := 0.14 * (1.0 - pow(t, 2.2)) + 0.006
			var wide := 1.0 + 2.3 * exp(-pow((z - 0.30) / 0.30, 2.0))  # the hood
			var flat_ := 1.0 - 0.35 * exp(-pow((z - 0.30) / 0.30, 2.0))
			r *= smoothstep(-0.36, -0.12, z) * 0.95 + 0.05
			for s in S + 1:
				var a := TAU * s / S
				st.set_normal(Vector3(cos(a) / wide, sin(a), 0).normalized())
				st.set_uv(Vector2(float(s) / S, t))
				st.add_vertex(Vector3(cos(a) * r * wide, sin(a) * r * flat_ + 0.10 * exp(-pow(z / 0.45, 2.0)), z))
		for i in N:
			for s in S:
				var k := i * (S + 1) + s
				for q in [0, 1, S + 1, 1, S + 2, S + 1]:
					st.add_index(k + q)
		_meshes["serpent"] = st.commit()
	return _meshes["serpent"]


## Wings spread along x, feathers trailing to +Z. `body` adds head, trunk and tail.
static func eagle(body := true) -> ArrayMesh:
	var key := "eagle%s" % body
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feather := func(root_: Vector3, tip: Vector3, wide: float) -> void:
		var dir := (tip - root_).normalized()
		var side := dir.cross(Vector3.UP).normalized() * wide
		var shape := [[0.0, 0.5], [0.35, 1.0], [0.8, 0.9], [1.0, 0.0]]
		for i in 3:
			var a: Vector3 = root_.lerp(tip, shape[i][0])
			var b: Vector3 = root_.lerp(tip, shape[i + 1][0])
			var wa: Vector3 = side * shape[i][1]
			var wb: Vector3 = side * shape[i + 1][1]
			for q: Array in [[a - wa, 0.0], [a + wa, 1.0], [b + wb, 1.0], [a - wa, 0.0], [b + wb, 1.0], [b - wb, 0.0]]:
				# Tilted normals give every feather a lit and a shaded side.
				st.set_normal((Vector3.UP + side.normalized() * (float(q[1]) * 1.6 - 0.8)).normalized())
				st.set_uv(Vector2(q[1], 0.5))
				st.add_vertex(q[0])
	for s: float in [-1.0, 1.0]:
		var bones := [Vector3(0.10, 0.02, 0.0), Vector3(0.55, 0.10, -0.22), Vector3(1.05, 0.08, -0.12), Vector3(1.45, 0.04, 0.08)]
		for i in 11:
			var t := i / 10.0 * 3.0
			var k := mini(int(t), 2)
			var at: Vector3 = bones[k].lerp(bones[k + 1], t - k)
			var spread := lerpf(0.05, 1.05, pow(i / 10.0, 1.6))
			var long := lerpf(0.50, 0.95, i / 10.0)
			var tip := at + Vector3(sin(spread), -0.03, cos(spread)) * long
			feather.call(at * Vector3(s, 1, 1), tip * Vector3(s, 1, 1), 0.10)
			# Short coverts over the roots.
			feather.call((at + Vector3(0, 0.03, -0.05)) * Vector3(s, 1, 1), at.lerp(tip, 0.45) * Vector3(s, 1, 1) + Vector3(0, 0.03, 0), 0.10)
	if body:
		for i in 5:
			var a := (i - 2) * 0.22
			feather.call(Vector3(0, 0, 0.45), Vector3(sin(a) * 0.7, 0, 0.45 + cos(a) * 0.7), 0.09)
	st.index()
	st.generate_tangents()
	var parts := [[st.commit(), Transform3D.IDENTITY]]
	if body:
		parts.append([lathe(PackedVector2Array([Vector2(0.0, -0.62), Vector2(0.10, -0.42), Vector2(0.17, 0.0), Vector2(0.12, 0.30), Vector2(0.085, 0.42), Vector2(0.10, 0.52), Vector2(0.085, 0.62), Vector2(0.03, 0.70), Vector2(0.0, 0.84)]), 10), _at(Vector3.ZERO, Vector3(-90, 0, 0))])
	return _baked(key, parts)


## A crescent wave about 2 units wide and 1 tall, breaking towards -Z.
static func water_wave() -> ArrayMesh:
	if not _meshes.has("wave"):
		var side := [Vector2(1.5, 0.0), Vector2(1.0, 0.16), Vector2(0.55, 0.45), Vector2(0.25, 0.78), Vector2(0.0, 0.98), Vector2(-0.24, 1.04), Vector2(-0.44, 0.96), Vector2(-0.54, 0.80), Vector2(-0.50, 0.66)]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const U := 24
		for i in side.size():
			for u in U + 1:
				var x := 2.0 * u / U - 1.0
				var tall := pow(cos(x * PI * 0.5), 0.6) if absf(x) < 1.0 else 0.0
				st.set_uv(Vector2(float(u) / U, float(i) / (side.size() - 1)))
				st.add_vertex(Vector3(x, side[i].y * tall, side[i].x * (0.45 + 0.55 * tall) + x * x * 0.9))
		for i in side.size() - 1:
			for u in U:
				var k := i * (U + 1) + u
				for q in [0, 1, U + 1, 1, U + 2, U + 1]:
					st.add_index(k + q)
		st.generate_normals()
		_meshes["wave"] = st.commit()
	return _meshes["wave"]


static func _rock(parent: Node3D, at: Vector3, size: float, euler := Vector3.ZERO) -> Node3D:
	if not _meshes.has("rock"):
		_meshes["rock"] = load("res://assets/models/battle_rock.glb")
	var r: Node3D = (_meshes["rock"] as PackedScene).instantiate()
	r.scale = Vector3.ONE * size
	r.rotation = euler
	r.position = at
	parent.add_child(r)
	return r


static func _petal() -> Texture2D:
	if not _meshes.has("petal"):
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var p := Vector2(x - 15.5, y - 15.5) / 15.5
				var half := 0.50 * sqrt(maxf(0.0, 1.0 - p.y * p.y)) * (0.75 - 0.35 * p.y)
				img.set_pixel(x, y, Color(1, 1, 1, clampf((half - absf(p.x)) * 9.0, 0.0, 1.0)))
		_meshes["petal"] = ImageTexture.create_from_image(img)
	return _meshes["petal"]


# ---------------------------------------------------------------------------
# Charge: around the hero, who may keep moving. Forward is -Z.
# ---------------------------------------------------------------------------

static func charge(id: String, caster: Node3D, windup: float) -> void:
	var pal := VFXSpawner.get_astra_palette(id)
	if float(pal["sky_duration"]) > 0.0:
		VFXSpawner.request_sky_mood(pal["sky_tint"], pal["sky_duration"])
	var life := windup + 1.3
	var n := _node(caster, caster.global_position, life + 0.6)
	n.rotation = Vector3.ZERO
	n.position.y = 0.0
	var c1: Color = pal["primary"]
	var c2: Color = pal["secondary"]
	var chest := Vector3(0, 1.35, 0)
	_light(n, c1, 1.7, 7.0, windup + 0.5, Vector3(0, 1.6, -0.6))
	match id:
		"agneyastra":
			for k in 3:
				var r := _ribbon(n, _coil(1.15, 0.45, 2.3, 1.3, k * TAU / 3.0), 0.20, EMBER, FIRE, {"density": 0.45, "rag": 0.8, "gain": 1.5})
				_draw_on(r, windup)
				_live_for(r, windup + 0.35)
			for k in 7:
				var a := k * TAU / 7.0
				_live_for(_flame(n, Vector3(cos(a), 0, sin(a)) * 1.15, Vector2(0.75, 1.0)), windup + 0.55)
			_specks(n, Color(EMBER, 1.0), 22, 0.09, Vector2(1.0, 3.2), {"to": FIRE, "ring": 1.1, "spread": 20.0, "gravity": Vector3(0, 2, 0), "burst": 0.3})
			_live_for(_disc(n, CRACKS, Vector3(0, 0.04, 0), 1.9, EMBER, FIRE, false, {"density": 0.6}), windup + 1.2, 0.0, 0.1, 0.5, true)
		"varunastra":
			for k in 3:
				var r := _ribbon(n, _coil(1.5, 0.9, 1.5, 1.1, k * TAU / 3.0, 0.15), 0.24, Color(0.95, 1.0, 1.0), Color(0.08, 0.50, 0.90), {"density": 0.8, "rag": 0.45, "gain": 1.05, "core": 0.25})
				_draw_on(r, windup * 0.9)
				_live_for(r, windup + 0.4)
			_live_for(_disc(n, RIPPLES, Vector3(0, 0.05, 0), 2.6, Color(0.9, 1.0, 1.0), Color(0.10, 0.50, 0.85), false, {"density": 0.7}), windup + 0.9, 0.0, 0.1, 0.5, true)
			_specks(n, Color(0.80, 0.95, 1.0, 0.9), 26, 0.10, Vector2(2.0, 4.6), {"mix": true, "ring": 1.4, "spread": 25.0, "gravity": Vector3(0, -9, 0), "burst": 0.5})
		"nagastra":
			for k in 2:
				var s := _put(n, _serpent_coil(k * PI), _spirit(Color(0.75, 1.0, 0.45), Color(0.05, 0.62, 0.24), 0.75, {"scales": true}))
				_live_for(s, windup + 0.75, 0.0, 0.1, 0.3)
				s.scale = Vector3(1, 0.05, 1)
				var tw := s.create_tween().set_parallel(true)
				tw.tween_property(s, "scale", Vector3.ONE, windup).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(s, "rotation:y", -3.2, windup + 0.75)
			_specks(n, Color(0.20, 0.75, 0.30, 0.40), 14, 0.9, Vector2(0.3, 1.0), {"mix": true, "ring": 1.0, "gravity": Vector3.ZERO, "grow": 1.8, "burst": 0.5})
		"indrastra":
			var tip := Vector3(-0.35, 2.75, -0.2)
			_bolt(n, tip + Vector3(randf_range(-3, 3), 15, -2), tip, 0.16, Color.WHITE, c1, 3, windup * 0.45, 4, 0.8)
			for k in 4:
				var a := k * TAU / 4.0 + 0.4
				_bolt(n, tip, Vector3(cos(a) * 1.7, 0.05, sin(a) * 1.7), 0.05, Color.WHITE, c1, 3, windup * 0.6 + k * 0.03, 1, 0.22)
			_live_for(_disc(n, GLOW, tip, 0.9, Color.WHITE, c1, true), windup + 0.4)
			_specks(n, Color(0.85, 0.85, 1.0), 16, 0.07, Vector2(2.0, 5.0), {"gravity": Vector3(0, -9, 0), "burst": 0.7}).position = tip
		"brahmastra":
			var halo := _disc(n, MANDALA, chest + Vector3(0, 0.35, 0.75), 2.0, PALE_GOLD, GOLD, false, {"spin": 0.8, "density": 0.25, "gain": 1.25})
			halo.rotation.x = PI * 0.5
			_live_for(halo, windup + 1.0, 0.0, 0.2, 0.35)
			_grow(halo, Vector3.ONE * 0.5, Vector3.ONE * 2.0, windup + 0.1)
			_live_for(_disc(n, LOTUS, Vector3(0, 0.05, 0), 2.4, PALE_GOLD, GOLD, false, {"spin": 0.3}), windup + 1.1, 0.0, 0.15)
			for k in 9:
				var a := k * TAU / 9.0
				var out := chest + Vector3(cos(a), sin(a) * 0.9 + 0.5, 0.5).normalized() * 2.6
				var r := _ribbon(n, PackedVector3Array([out, out.lerp(chest, 0.5), chest + Vector3(0, 0, -0.5)]), 0.05, PALE_GOLD, GOLD, {"rag": 0.2})
				_draw_on(r, windup * 0.8, k * 0.012)
				_live_for(r, windup + 0.15)
		"pashupatastra":
			var t := _put(n, trident(), _spirit(Color(1.0, 0.75, 0.95), c1, 0.25, {"gain": 1.4}), Vector3(0, 1.1, 0.75))
			t.scale = Vector3.ONE * 1.9
			_live_for(t, windup + 0.9, 0.0, 0.15, 0.4)
			t.create_tween().tween_property(t, "position:y", 2.1, windup + 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_live_for(_disc(n, FLARE, Vector3(0, 1.82, -0.28), 0.8, Color.WHITE, c1, true, {"spin": 1.0}), windup + 0.2, 0.0, 0.3)
			_live_for(_disc(n, CRACKS, Vector3(0, 0.04, 0), 2.4, Color(1.0, 0.7, 0.95), c1, false, {"density": 0.5}), windup + 1.2, 0.0, 0.1, 0.5, true)
			for k in 2:
				var r := _ribbon(n, _coil(1.3, 0.7, 2.7, 1.2, k * PI), 0.12, c2.lightened(0.4), c1 if k else c2, {"rag": 0.6, "density": 0.4})
				_draw_on(r, windup)
				_live_for(r, windup + 0.4)
		"narayanastra":
			for k in 5:
				var a := deg_to_rad(-60.0 + 30.0 * k)
				var d := _disc(n, CHAKRA, chest + Vector3(sin(a) * 1.35, 0.25 + cos(a) * 1.05, 0.55), 0.5, PALE_GOLD, GOLD, true, {"spin": 7.0, "density": 0.45})
				_live_for(d, windup + 0.40, k * 0.035, 0.15, 0.25)
				_grow(d, Vector3.ONE * 0.1, Vector3.ONE * 0.5, 0.18, k * 0.035)
			_live_for(_disc(n, LOTUS, Vector3(0, 0.05, 0), 2.0, Color(0.70, 0.88, 1.0), Color(0.16, 0.36, 0.95), false, {"spin": -0.5}), windup + 0.9, 0.0, 0.15)
		"vajrastra":
			var v := _put(n, vajra(), _spirit(Color.WHITE, c2, 0.9, {"gain": 1.3}), Vector3(0.35, 3.3, 0.1))
			v.scale = Vector3.ONE * 1.1
			_live_for(v, windup + 0.05, 0.0, 0.2, 0.1)
			var tw := v.create_tween().set_parallel(true)
			tw.tween_property(v, "position", Vector3(0.38, 2.15, 0.15), windup).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(v, "rotation", Vector3(1.2, 9.0, 0), windup)
			_bolt(n, Vector3(0.38, 9.0, 0.1), Vector3(0.38, 2.3, 0.1), 0.13, Color.WHITE, c1, 2, windup * 0.5, 2, 0.5)
			_wave(n, Vector3(0, 0.06, 0), 2.6, c2, c1, 0.5, windup)
			_specks(n, c1.lightened(0.4), 18, 0.08, Vector2(2, 5), {"gravity": Vector3(0, -10, 0), "burst": 0.6}).position = Vector3(0.38, 2.2, 0.1)
		"vayavyastra":
			for k in 2:
				_live_for(_funnel(n, 1.1 + k * 0.5, 1.25 + k * 0.5, 2.2 + k * 0.5, 3.4, Color(0.75, 0.90, 0.88), c1, {"density": 0.40, "gain": 0.42, "whirl": 1.9 - k * 0.7, "bands": 4.0 + k}), windup + 0.75, 0.0, 0.2)
			_specks(n, Color(DUST.lightened(0.25), 0.5), 20, 0.7, Vector2(1.0, 2.4), {"mix": true, "ring": 1.3, "spread": 40.0, "tangent": 9.0, "gravity": Vector3(0, 1, 0), "grow": 1.6})
			_specks(n, Color(0.45, 0.52, 0.20), 14, 0.13, Vector2(1.5, 3.5), {"mix": true, "picture": _petal(), "ring": 1.2, "tangent": 14.0, "gravity": Vector3(0, 1.5, 0), "life": 1.1, "grow": 0.8})
		"garudastra":
			var w := _put(n, eagle(false), _spirit(PALE_GOLD, GOLD, 0.35, {"motion": 2, "beat": 7.0, "amount": 0.22, "gain": 1.25}), Vector3(0, 1.75, 0.35))
			w.rotation = Vector3(-1.25, 0, 0)
			_live_for(w, windup + 0.75, 0.0, 0.15, 0.4)
			_grow(w, Vector3(0.3, 0.6, 1.0), Vector3(1.55, 1.55, 1.55), windup + 0.05)
			_specks(n, Color(1.0, 0.80, 0.35), 16, 0.20, Vector2(1.0, 3.0), {"mix": true, "picture": _petal(), "ball": 0.9, "gravity": Vector3(0, -1.5, 0), "life": 1.2, "grow": 0.9}).position = chest
		"suryastra":
			var sun := _disc(n, SUN, Vector3(0, 1.4, 1.1), 1.2, Color(1.0, 0.97, 0.78), Color(1.0, 0.55, 0.10), true, {"spin": 0.25, "gain": 0.95})
			_live_for(sun, windup + 0.85, 0.0, 0.2, 0.4)
			_grow(sun, Vector3.ONE * 0.6, Vector3.ONE * 2.0, windup + 0.1)
			sun.create_tween().tween_property(sun, "position:y", 2.5, windup + 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_live_for(_disc(n, MANDALA, Vector3(0, 0.05, 0), 2.1, PALE_GOLD, c1, false, {"spin": 0.6}), windup + 0.8, 0.0, 0.15)
		"parvatastra":
			_live_for(_disc(n, CRACKS, Vector3(0, 0.04, 0), 2.8, c2, c1, false, {"density": 0.75, "gain": 0.9}), windup + 1.3, windup * 0.55, 0.05, 0.5, true)
			for k in 7:
				var a := k * TAU / 7.0 + 0.3
				var size := randf_range(0.10, 0.22)
				var r := _rock(n, Vector3(cos(a) * 1.5, -0.4, sin(a) * 1.5), size, Vector3(k, k * 2.0, 0))
				var tw := r.create_tween()
				tw.tween_interval(windup * 0.5 + k * 0.01)
				tw.tween_property(r, "position:y", randf_range(1.2, 2.3), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(r, "position:y", 14.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(r.queue_free)
			_dust(n, 20, 1.2, 3.0, 1.2)
			_stones(n, 14, 6.0)
		"sammohanastra":
			var l := _disc(n, LOTUS, Vector3(0, 0.05, 0), 2.3, Color(1.0, 0.88, 0.97), c1, false, {"spin": 0.7, "density": 0.45})
			_live_for(l, windup + 1.0, 0.0, 0.15)
			_grow(l, Vector3.ONE * 0.3, Vector3.ONE * 2.3, windup + 0.2)
			_specks(n, Color(1.0, 0.66, 0.90), 22, 0.17, Vector2(0.4, 1.4), {"mix": true, "picture": _petal(), "ring": 1.3, "tall": 1.6, "tangent": 5.0, "gravity": Vector3(0, 0.5, 0), "life": 1.3, "burst": 0.6, "grow": 0.9})
			_live_for(_disc(n, SPIRAL, chest + Vector3(0, 0.2, 0.7), 1.3, Color(1.0, 0.85, 0.97), c1, true, {"density": 0.2, "gain": 0.8}), windup + 0.5, 0.0, 0.3)
		"bhargavastra":
			var x := _put(n, axe(), _spirit(Color(1.0, 0.9, 0.6), c1, 0.35, {"gain": 1.4}), Vector3(0, 1.2, 0.8))
			x.scale = Vector3.ONE * 1.9
			_live_for(x, windup + 0.9, 0.0, 0.15, 0.4)
			x.create_tween().tween_property(x, "position:y", 2.3, windup + 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			for k in 5:
				var a := k * TAU / 5.0
				_live_for(_flame(n, Vector3(cos(a), 0, sin(a)) * 1.2, Vector2(0.6, 0.8)), windup + 0.7)
		"vasavishakti":
			for k in 5:
				var a := k * TAU / 5.0
				_bolt(n, Vector3(cos(a) * 1.8, 0.05, sin(a) * 1.8), Vector3(0.35, 2.1, 0.3), 0.05, Color.WHITE, c1, 3, k * 0.04, 1, 0.25)
			_bolt(n, Vector3(1, 14, 2), Vector3(0.35, 2.2, 0.3), 0.15, Color.WHITE, c1, 2, windup * 0.5, 3, 0.8)
			var s := _put(n, spear(), _spirit(Color.WHITE, GOLD, 0.9, {"gain": 1.4}), Vector3(0.38, 2.0, 0.35))
			s.rotation.x = 0.1
			_live_for(s, windup + 0.03, 0.0, 0.3, 0.05)
			_live_for(_disc(n, FLARE, Vector3(0.38, 2.0, -0.9), 1.0, Color.WHITE, c1, true), windup + 0.05, 0.0, 0.5, 0.1)
		"brahmashirsha":
			for k in 4:
				var a := deg_to_rad(-66.0 + 44.0 * k)
				var f := _put(n, _quad(), _mat("face", {"seed": k * 5.0}), chest + Vector3(sin(a) * 1.75, 0.55 + cos(a) * 1.25, 0.8))
				_live_for(f, windup + 0.75, k * 0.03, 0.2, 0.35)
				_grow(f, Vector3.ONE * 0.2, Vector3.ONE * 0.85, windup, k * 0.03)
			for k in 8:
				var a := k * TAU / 8.0
				_live_for(_flame(n, Vector3(cos(a), 0, sin(a)) * 1.5, Vector2(0.8, 1.3), EMBER, c1), windup + 0.7)
			_live_for(_disc(n, CRACKS, Vector3(0, 0.04, 0), 2.7, EMBER, c1, false, {"density": 0.7}), windup + 1.3, 0.0, 0.1, 0.5, true)


static func _quad() -> Mesh:
	if not _meshes.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_meshes["quad"] = q
	return _meshes["quad"]


## A cobra wound up around the hero, head reared over the shoulder.
static func _serpent_coil(phase: float) -> ArrayMesh:
	var key := "coil %.1f" % phase
	if _meshes.has(key):
		return _meshes[key]
	var line := _coil(1.05, 0.72, 2.0, 1.55, phase, 0.12, 56)
	# The neck leans out and forward.
	for i in range(48, 57):
		var t := (i - 47) / 9.0
		line[i] += Vector3(line[i].x, 0, line[i].z).normalized() * 0.35 * t * t + Vector3(0, 0.22 * t, 0)
	_meshes[key] = _tube(line, func(t: float) -> Vector2:
		var hood := exp(-pow((t - 0.92) / 0.035, 2.0))
		var r := 0.085 * smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(0.965, 1.0, t) * 0.9) + 0.004
		return Vector2(r * (1.0 + hood * 1.7), r * (1.0 - hood * 0.3)))
	return _meshes[key]


## Tube along a line; `size` gives half width (sideways) and half height at 0..1.
static func _tube(line: PackedVector3Array, size: Callable, sides := 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := line.size()
	for i in n:
		var t := float(i) / (n - 1)
		var dir := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir)
		var r: Vector2 = size.call(t)
		for s in sides + 1:
			var a := TAU * s / sides
			st.set_normal((side * cos(a) * r.y + up * sin(a) * r.x).normalized())
			st.set_uv(Vector2(float(s) / sides, t))
			st.add_vertex(line[i] + side * cos(a) * r.x + up * sin(a) * r.y)
	for i in n - 1:
		for s in sides:
			var k := i * (sides + 1) + s
			for q in [0, 1, sides + 1, 1, sides + 2, sides + 1]:
				st.add_index(k + q)
	return st.commit()


# ---------------------------------------------------------------------------
# Warning on the ground where an astra will fall from the sky
# ---------------------------------------------------------------------------

## Must cover the whole pattern: it is what the other hero dodges by.
static func mark(id: String, parent: Node, at: Vector3, radius: float, secs: float) -> void:
	var pal := VFXSpawner.get_astra_palette(id)
	var n := _node(parent, Vector3(at.x, 0.0, at.z), secs + 0.5)
	_live_for(_disc(n, MANDALA, Vector3(0, 0.07, 0), radius, pal["secondary"], pal["primary"], false, {"spin": 0.5, "density": 0.45}), secs, 0.0, 0.08, 0.25)
	# A second ring closes in as the first warhead comes down.
	var i := _disc(n, RING, Vector3(0, 0.08, 0), radius * 1.6, pal["secondary"], pal["primary"], false, {"density": 0.4})
	_live_for(i, 0.55, 0.0, 0.1, 0.2)
	i.create_tween().tween_property(i, "scale", Vector3.ONE * radius * 0.3, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


# ---------------------------------------------------------------------------
# Loose: the instant it leaves
# ---------------------------------------------------------------------------

static func loose(id: String, parent: Node, origin: Vector3, dir: Vector3) -> void:
	var pal := VFXSpawner.get_astra_palette(id)
	var c1: Color = pal["primary"]
	var c2: Color = pal["secondary"]
	var n := _node(parent, origin, 1.6)
	n.look_at(origin + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	_light(n, c1, 2.0, 8.0, 0.3)
	var back := Vector3(0, 0, 1)
	match id:
		"agneyastra", "suryastra":
			_specks(n, Color(EMBER, 1.0), 20, 0.12, Vector2(4, 12), {"to": c1, "dir": Vector3(0, 0, -1), "spread": 24.0, "life": 0.45, "local": true})
			_wave_up(n, 1.5, c2, c1)
		"varunastra":
			_specks(n, Color(0.85, 0.97, 1.0, 0.95), 30, 0.14, Vector2(4, 9), {"mix": true, "dir": Vector3(0, 0.3, -1), "spread": 50.0, "gravity": Vector3(0, -10, 0)})
		"nagastra":
			_specks(n, Color(0.45, 0.95, 0.35), 16, 0.10, Vector2(3, 7), {"dir": Vector3(0, 0, -1), "spread": 45.0, "gravity": Vector3(0, -8, 0), "local": true})
		"brahmastra":
			_wave_up(n, 2.2, PALE_GOLD, GOLD, 0.0, -1.2)
			_live_for(_disc(n, FLARE, Vector3.ZERO, 1.5, PALE_GOLD, GOLD, true, {"spin": 0.6, "gain": 0.9}), 0.30, 0.0, 0.1, 0.7)
		"narayanastra":
			_wave_up(n, 1.6, PALE_GOLD, Color(0.25, 0.45, 1.0))
		"vayavyastra":
			for k in 3:
				_wave_up(n, 1.2 + k * 0.8, c2, c1, k * 0.07, -1.5 * k)
			# Everything loose is blown outwards.
			var foot := _node(parent, Vector3(origin.x, 0.1, origin.z), 1.8)
			_wave(foot, Vector3(0, 0.05, 0), 9.0, c2, c1, 0.7)
			_dust(foot, 26, 1.6, 12.0, 1.0)
		"garudastra":
			_specks(n, Color(1.0, 0.82, 0.40), 14, 0.22, Vector2(2, 5), {"mix": true, "picture": _petal(), "spread": 80.0, "gravity": Vector3(0, -2, 0), "life": 1.1, "grow": 0.8})
		"sammohanastra":
			for k in 3:
				_wave_up(n, 0.7 + k * 0.35, c2, c1, k * 0.09)
		"parvatastra":
			pass
		"bhargavastra":
			# A sheaf of arrows climbs into the sky.
			for k in 8:
				var a := k * TAU / 8.0
				var s := Node3D.new()
				parent.add_child(s)
				s.global_position = origin + Vector3(0, 0.6, 0)
				var to := origin + Vector3(cos(a) * 1.6, 26.0, sin(a) * 1.6) + Vector3(dir.x, 0, dir.z) * 7.0
				s.look_at(to, Vector3.RIGHT)
				trail(s, 3.2, 0.10, EMBER, c1, {"gain": 1.6})
				var tw := s.create_tween()
				tw.tween_interval(k * 0.02)
				tw.tween_property(s, "global_position", to, 0.42)
				tw.tween_callback(s.queue_free)
		"vasavishakti":
			for k in 3:
				_wave_up(n, 1.1 + k * 0.6, GOLD, c1, k * 0.05, -1.6 - 2.4 * k)
			_live_for(_disc(n, FLARE, Vector3.ZERO, 1.7, Color.WHITE, c1, true, {"gain": 0.9}), 0.22, 0.0, 0.1, 0.7)
			_specks(n, c2, 18, 0.10, Vector2(4, 10), {"dir": back, "spread": 40.0, "local": true, "life": 0.5})
		"brahmashirsha":
			for k in 4:
				var a := (k + 0.5) * TAU / 4.0
				var s := Node3D.new()
				parent.add_child(s)
				s.global_position = origin + Vector3(cos(a) * 1.2, 1.4, sin(a) * 0.4)
				_put(s, _quad(), _mat("face", {"seed": k * 5.0})).scale = Vector3.ONE * 0.8
				trail(s, 3.0, 0.55, EMBER, c1, {"rag": 0.8, "density": 0.5})
				var tw := s.create_tween()
				tw.tween_property(s, "global_position", s.global_position + Vector3(dir.x * 8.0, 26.0, dir.z * 8.0), 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tw.tween_callback(s.queue_free)
				s.look_at(s.global_position + Vector3(dir.x * 8.0, 26.0, dir.z * 8.0), Vector3.RIGHT)
		_:
			_wave_up(n, 1.6, c2, c1)
			_specks(n, c2, 14, 0.09, Vector2(3, 9), {"dir": Vector3(0, 0, -1), "spread": 30.0, "life": 0.4, "local": true})


## A ring standing across the line of flight.
static func _wave_up(n: Node3D, radius: float, hot: Color, body: Color, delay := 0.0, ahead := 0.0) -> void:
	_wave(n, Vector3(0, 0, ahead), radius, hot, body, 0.35, delay).rotation.x = PI * 0.5


# ---------------------------------------------------------------------------
# Flight. Children of the projectile, which points along -Z.
# ---------------------------------------------------------------------------

## Returns a node that must stay on the ground under the projectile, or null.
static func dress(id: String, p: Node3D, lit := true) -> Node3D:
	var pal := VFXSpawner.get_astra_palette(id)
	var c1: Color = pal["primary"]
	var c2: Color = pal["secondary"]
	if lit:
		var l := OmniLight3D.new()
		l.light_color = c1
		l.light_energy = 1.2
		l.omni_range = 6.0
		l.shadow_enabled = false
		p.add_child(l)
	match id:
		"agneyastra":
			trail(p, 5.5, 0.55, EMBER, FIRE, {"rag": 0.9, "density": 0.55, "grain": 7.0, "gain": 1.6})
			trail(p, 3.0, 0.28, Color(1.0, 0.95, 0.75), EMBER, {"rag": 0.5})
			var head := _flame(p, Vector3(0, 0, -0.9), Vector2(1.2, 2.6))
			head.rotation.x = PI * 0.5  # licks backwards
			_specks(p, Color(EMBER, 1.0), 20, 0.10, Vector2(0.3, 1.6), {"to": FIRE, "once": false, "gravity": Vector3(0, 1.2, 0), "life": 0.7})
		"varunastra":
			trail(p, 3.0, 0.25, Color(0.95, 1.0, 1.0), Color(0.15, 0.6, 0.95), {"density": 0.7})
			for k in 2:
				_spiral_trail(p, 4.0, 0.45, 2.0, k * PI, 0.14, Color(0.95, 1.0, 1.0), Color(0.10, 0.52, 0.92), {"density": 0.75})
			var g := Node3D.new()
			p.add_child(g)
			var w := _put(g, water_wave(), _mat("water", {}))
			w.scale = Vector3(0.7, 0.4, 0.8)
			w.create_tween().tween_property(w, "scale", Vector3(2.7, 2.3, 1.9), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			w.extra_cull_margin = 1.0
			_specks(g, Color(0.88, 0.97, 1.0, 0.9), 30, 0.22, Vector2(1.5, 4.0), {"mix": true, "once": false, "ball": 1.6, "life": 0.7, "spread": 50.0, "gravity": Vector3(0, -9, 0)}).position = Vector3(0, 1.4, 0)
			return g
		"nagastra":
			var s := _put(p, serpent(), _spirit(Color(0.80, 1.0, 0.45), Color(0.06, 0.62, 0.22), 0.85, {"motion": 1, "scales": true, "beat": 12.0, "gain": 1.25}))
			s.scale = Vector3.ONE * 1.25
			s.extra_cull_margin = 1.0
			for x in [-0.075, 0.075]:
				_disc(p, GLOW, Vector3(x * 1.3, 0.24, -0.22), 0.15, Color(1.0, 0.9, 0.4), Color(1.0, 0.25, 0.05), true, {"gain": 2.0})
			trail(p, 6.0, 0.42, Color(0.6, 1.0, 0.4), Color(0.05, 0.55, 0.18), {"rag": 0.9, "density": 0.25, "gain": 0.8})
			_specks(p, Color(0.25, 0.85, 0.30, 0.45), 16, 0.45, Vector2(0.1, 0.5), {"mix": true, "once": false, "gravity": Vector3(0, -0.5, 0), "life": 0.8, "grow": 1.8})
		"indrastra":
			trail(p, 7.0, 0.16, Color.WHITE, c1, {"gain": 1.8})
			_crackle(p, 6.0, 0.45, c1)
			_disc(p, GLOW, Vector3(0, 0, -0.6), 0.8, Color.WHITE, c1, true)
		"brahmastra":
			_disc(p, FLARE, Vector3(0, 0, -0.7), 1.3, PALE_GOLD, GOLD, true, {"spin": 2.0, "gain": 1.0})
			var ring := _disc(p, MANDALA, Vector3(0, 0, 0.2), 1.0, PALE_GOLD, GOLD, false, {"spin": 4.0})
			ring.rotation.x = PI * 0.5
			trail(p, 8.0, 0.42, PALE_GOLD, GOLD, {"rag": 0.4, "gain": 1.5})
			for k in 3:
				_spiral_trail(p, 6.0, 0.75, 1.6, k * TAU / 3.0, 0.07, PALE_GOLD, GOLD)
			_specks(p, PALE_GOLD, 18, 0.10, Vector2(0.2, 1.0), {"once": false, "gravity": Vector3.ZERO, "life": 0.8})
		"pashupatastra":
			for k in 2:  # round its trident arrow
				_spiral_trail(p, 6.5, 0.55, 2.2, k * PI, 0.22, Color(1.0, 0.7, 0.95), c1 if k else c2, {"rag": 0.6, "density": 0.4})
			trail(p, 5.0, 0.25, Color(1.0, 0.85, 1.0), c2)
		"narayanastra":
			_disc(p, CHAKRA, Vector3.ZERO, 0.62, PALE_GOLD, GOLD, true, {"spin": -14.0, "density": 0.6})
			trail(p, 4.5, 0.20, PALE_GOLD, Color(0.20, 0.42, 1.0), {"gain": 1.5})
		"vajrastra":
			var v := _put(p, vajra(), _spirit(Color.WHITE, c2, 0.95, {"gain": 1.35}))
			v.scale = Vector3.ONE * 0.95  # turns round the arrow's head
			v.position.z = -0.35
			v.create_tween().set_loops().tween_property(v, "rotation:z", -TAU, 0.32).from(0.0)
			trail(p, 6.0, 0.30, Color.WHITE, c1, {"gain": 1.6})
			_crackle(p, 4.0, 0.35, c1)
			_disc(p, GLOW, Vector3.ZERO, 1.0, c2, c1, true, {"gain": 0.8})
		"vayavyastra":
			var f := _funnel(p, 0.15, 0.55, 1.35, 5.5, c2, c1, {"density": 0.40, "gain": 0.60, "whirl": 3.0, "bands": 4.0, "sway": 0.2})
			f.rotation.x = PI * 0.5  # mouth open behind
			f.position.z = -0.8
			for k in 2:
				_spiral_trail(p, 5.0, 0.9, 2.0, k * PI, 0.12, c2, c1, {"density": 0.3})
			var g := Node3D.new()
			p.add_child(g)
			_specks(g, Color(DUST.lightened(0.2), 0.5), 24, 1.0, Vector2(0.8, 2.2), {"mix": true, "once": false, "ball": 0.6, "life": 0.8, "spread": 60.0, "gravity": Vector3(0, 0.5, 0), "grow": 1.8})
			return g
		"garudastra":
			var e := _put(p, eagle(), _spirit(PALE_GOLD, Color(1.0, 0.58, 0.12), 0.9, {"motion": 2, "beat": 16.0, "amount": 0.42, "gain": 1.2}))
			e.scale = Vector3.ONE * 1.15
			e.extra_cull_margin = 1.0
			trail(p, 4.0, 0.22, PALE_GOLD, GOLD, {"rag": 0.7})
			_specks(p, Color(1.0, 0.80, 0.35), 8, 0.18, Vector2(0.2, 0.8), {"mix": true, "picture": _petal(), "once": false, "gravity": Vector3(0, -1, 0), "life": 0.9, "grow": 0.9})
		"suryastra":
			_disc(p, SUN, Vector3.ZERO, 1.25, Color(1.0, 0.97, 0.80), Color(1.0, 0.55, 0.10), true, {"spin": 1.2, "gain": 1.05})
			trail(p, 9.0, 0.42, Color(1.0, 0.95, 0.75), Color(1.0, 0.50, 0.08), {"rag": 0.45, "gain": 1.5, "density": 0.4})
		"parvatastra":
			trail(p, 4.5, 0.75, DUST.lightened(0.3), DUST.darkened(0.2), {"rag": 0.9, "density": 0.8, "gain": 0.8, "core": 0.1})
		"sammohanastra":
			_disc(p, LOTUS, Vector3.ZERO, 0.7, Color(1.0, 0.92, 0.98), c1, true, {"spin": 3.0, "density": 0.5})
			for k in 3:
				_spiral_trail(p, 5.0, 0.5, 1.4, k * TAU / 3.0, 0.13, Color(1.0, 0.85, 0.96), c1, {"density": 0.35})
			_specks(p, Color(1.0, 0.68, 0.90), 16, 0.15, Vector2(0.2, 0.9), {"mix": true, "picture": _petal(), "once": false, "gravity": Vector3(0, -0.8, 0), "life": 1.0, "grow": 0.9})
		"bhargavastra":
			trail(p, 5.0, 0.16, EMBER, c1, {"gain": 1.7, "rag": 0.4})
		"vasavishakti":
			var s := WarGear.lit("shakti_spear", GOLD, 0.45)
			p.add_child(s)
			s.rotation.x = -PI * 0.5
			s.scale = Vector3.ONE * 1.25
			trail(p, 12.0, 0.22, Color.WHITE, c1, {"gain": 1.9, "rag": 0.2})
			_crackle(p, 7.0, 0.4, c1)
			_disc(p, FLARE, Vector3(0, 0, -1.2), 1.1, Color.WHITE, c1, true)
		"brahmashirsha":
			var f := _put(p, _quad(), _mat("face", {"seed": randf() * 20.0}))
			f.scale = Vector3.ONE * 1.35
			trail(p, 8.0, 1.0, EMBER, c1, {"rag": 0.9, "density": 0.6, "gain": 1.5})
			_specks(p, Color(0.16, 0.10, 0.08, 0.5), 14, 1.1, Vector2(0.2, 0.8), {"mix": true, "once": false, "gravity": Vector3(0, 0.5, 0), "life": 1.0, "grow": 2.0})
	return null


## Lightning playing around something that flies.
static func _crackle(p: Node3D, length: float, wild: float, color: Color) -> void:
	var t := Timer.new()
	t.wait_time = 0.05
	t.autostart = true
	p.add_child(t)
	t.timeout.connect(func() -> void:
		var i := _put(p, ribbon_mesh([{"points": _jag(Vector3(0, 0, -0.6), Vector3(0, 0, length), wild)}, {"points": _jag(Vector3(0, 0, 0), Vector3(randf_range(-1, 1), randf_range(-1, 1), length * 0.5), wild), "width": 0.5}], 0.09, Taper.TAIL), _mat("ribbon", {"hot": Color.WHITE, "body": color, "core": 0.6, "rag": 0.2, "gain": 1.7}))
		_live_for(i, 0.09, 0.0, 0.05, 0.5))


# ---------------------------------------------------------------------------
# Impact
# ---------------------------------------------------------------------------

static func impact(id: String, parent: Node, pos: Vector3, dir: Vector3) -> void:
	var pal := VFXSpawner.get_astra_palette(id)
	var c1: Color = pal["primary"]
	var c2: Color = pal["secondary"]
	var n := _node(parent, pos, 3.2)
	var g := _node(parent, Vector3(pos.x, 0.0, pos.z), 3.4)
	var up := Vector3(0, pos.y, 0)
	if id != "bhargavastra":
		_light(n, c1, 2.4, 11.0, 0.7, Vector3(0, 0.6, 0))
	match id:
		"agneyastra":
			# A pillar of fire, and flames left burning on the ground.
			for k in 3:
				var f := _flame(g, Vector3(0, -0.1, 0), Vector2(3.0 - k * 0.7, 6.8 - k * 1.3), EMBER, FIRE, {"smoky": 0.5, "speed": 1.9 + k * 0.4, "density": 0.55})
				_live_for(f, 1.5 - k * 0.15, k * 0.05, 0.08, 0.5)
				_grow(f, Vector3(1.6, 0.8, 1.6), f.scale, 0.28, k * 0.05)
			for k in 8:
				var a := k * TAU / 8.0 + 0.2
				_live_for(_flame(g, Vector3(cos(a), 0, sin(a)) * randf_range(1.7, 3.0), Vector2(0.9, randf_range(0.8, 1.6))), randf_range(1.6, 2.6), 0.08, 0.1, 0.4)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.8, EMBER, FIRE, false, {"density": 0.85}), 2.9, 0.0, 0.04, 0.4, true)
			_wave(g, Vector3(0, 0.08, 0), 4.4, EMBER, FIRE)
			_specks(g, Color(EMBER, 1.0), 40, 0.12, Vector2(3, 9), {"to": FIRE, "spread": 40.0, "gravity": Vector3(0, 1, 0), "drag": 3.0, "life": 1.4, "ring": 1.0})
		"varunastra":
			# The wave breaks: a crown of water, rings running out, rain.
			var w := _funnel(g, 1.5, 0.9, 2.6, 3.2, Color(0.95, 1.0, 1.0), Color(0.10, 0.52, 0.85), {"density": 0.85, "solid": 0.55, "whirl": 0.4, "rise": 1.6, "bands": 7.0})
			_live_for(w, 0.95, 0.0, 0.05, 0.6)
			_grow(w, Vector3(0.5, 0.15, 0.5), Vector3(1.1, 1.15, 1.1), 0.32)
			for k in 2:
				_wave(g, Vector3(0, 0.08 + k * 0.02, 0), 4.6 - k, Color(0.95, 1.0, 1.0), Color(0.16, 0.60, 0.92), 0.7, k * 0.14)
			_live_for(_disc(g, RIPPLES, Vector3(0, 0.05, 0), 4.2, Color(0.92, 1.0, 1.0), Color(0.10, 0.45, 0.75), false, {"density": 0.8, "gain": 0.9}), 2.4, 0.05, 0.05, 0.5, true)
			_specks(g, Color(0.86, 0.96, 1.0, 0.95), 60, 0.17, Vector2(4, 10), {"mix": true, "spread": 38.0, "gravity": Vector3(0, -13, 0), "life": 1.2, "ring": 0.8})
			_specks(g, Color(0.85, 0.95, 1.0, 0.45), 14, 1.6, Vector2(1, 3), {"mix": true, "spread": 80.0, "gravity": Vector3(0, -1, 0), "life": 1.0, "grow": 1.8})
		"nagastra":
			# Coils close around the struck spot, venom hangs in the air.
			var a_coil := _put(g, _serpent_coil(0.0), _spirit(Color(0.8, 1.0, 0.45), Color(0.06, 0.60, 0.22), 0.85, {"scales": true, "gain": 1.2}))
			_live_for(a_coil, 1.3, 0.0, 0.08, 0.35)
			_grow(a_coil, Vector3(2.2, 0.5, 2.2), Vector3(0.82, 1.0, 0.82), 0.3)
			a_coil.create_tween().tween_property(a_coil, "rotation:y", 7.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			for s in [-1.0, 1.0]:
				# Two fangs.
				var fang := _ribbon(n, _bend(Vector3(s * 0.22, 0.75, 0), Vector3(s * 0.24, 0.1, 0), Vector3(s * 0.05, -0.45, 0)), 0.10, Color.WHITE, c1, {"rag": 0.1, "gain": 1.6}, Taper.TAIL)
				_draw_on(fang, 0.08)
				_live_for(fang, 0.35)
			_specks(g, Color(0.16, 0.62, 0.22, 0.5), 26, 1.5, Vector2(0.4, 1.8), {"mix": true, "ring": 1.0, "spread": 70.0, "gravity": Vector3(0, 0.3, 0), "life": 2.0, "drag": 0.8, "grow": 1.8})
			_specks(n, Color(0.60, 1.0, 0.35), 22, 0.12, Vector2(2, 6), {"gravity": Vector3(0, -10, 0)})
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 2.4, c2, c1, false, {"density": 0.6}), 2.2, 0.0, 0.05, 0.4, true)
		"indrastra":
			# The sky answers three times.
			for k in 3:
				var at := Vector3(randf_range(-0.7, 0.7), 0.05, randf_range(-0.7, 0.7)) * k
				_bolt(g, at + Vector3(randf_range(-4, 4), 22, randf_range(-4, 4)), at, 0.30 - k * 0.05, Color.WHITE, c1, 2, k * 0.13, 5, 1.0)
				_wave(g, at + Vector3(0, 0.07, 0), 3.2, Color.WHITE, c1, 0.4, k * 0.13)
			for k in 7:
				var a := k * TAU / 7.0
				_bolt(g, Vector3(0, 0.12, 0), Vector3(cos(a), 0.03, sin(a)) * randf_range(2.6, 4.0), 0.06, Color.WHITE, c1, 3, 0.08 + k * 0.03, 1, 0.3)
			_live_for(_disc(n, GLOW, Vector3.ZERO, 2.6, Color.WHITE, c1, true), 0.4, 0.0, 0.05, 0.8)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.2, Color.WHITE, c1, false, {"density": 0.7}), 2.0, 0.0, 0.04, 0.5, true)
			_specks(g, Color(0.85, 0.85, 1.0), 26, 0.09, Vector2(3, 9), {"gravity": Vector3(0, -12, 0), "spread": 60.0})
		"brahmastra":
			# A pillar of heaven, a golden dome, a lotus burned into the earth.
			for k in 2:
				var b := _funnel(g, 2.2 - k * 1.2, 1.7 - k * 0.95, 1.9 - k * 1.0, 34.0, PALE_GOLD, GOLD if k == 0 else Color(1.0, 0.88, 0.5), {"density": 0.35 + k * 0.4, "solid": 0.45 + k * 0.35, "gain": 0.45 + k * 0.30, "whirl": 0.5, "twist": 6.0, "rise": -2.0, "sway": 0.0})
				_live_for(b, 1.6, 0.0, 0.06, 0.5)
				_grow(b, Vector3(0.1, 1, 0.1), Vector3.ONE, 0.25)
			var dome := _put(g, _ball(), _spirit(PALE_GOLD, GOLD, 0.0, {"gain": 0.6}))
			_live_for(dome, 0.8, 0.0, 0.05, 0.8)
			_grow(dome, Vector3.ONE * 0.6, Vector3.ONE * 7.0, 0.7)
			for k in 3:
				_wave(g, Vector3(0, 0.08 + k * 0.02, 0), 8.5 - k * 1.5, EMBER, GOLD, 0.8, k * 0.12)
			_live_for(_disc(g, LOTUS, Vector3(0, 0.06, 0), 5.6, PALE_GOLD, GOLD, false, {"spin": 0.25, "density": 0.4}), 2.9, 0.05, 0.05, 0.4)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 5.0, EMBER, GOLD, false, {"density": 0.7}), 3.0, 0.0, 0.05, 0.4, true)
			_specks(g, PALE_GOLD, 46, 0.14, Vector2(3, 13), {"spread": 30.0, "gravity": Vector3(0, 2, 0), "drag": 4.0, "life": 1.7, "ring": 2.0})
			_dust(g, 30, 2.4, 10.0, 2.0)
			_stones(g, 20, 10.0)
		"pashupatastra":
			# The trident stands in the earth and splits it.
			var t := WarGear.lit("trishula", c1, 0.5)
			g.add_child(t)
			t.position.y = 6.0
			t.rotation = Vector3(PI, 0.6, 0)
			t.scale = Vector3.ONE * 2.2
			var tw := t.create_tween()
			tw.tween_property(t, "position:y", 1.3, 0.10).set_ease(Tween.EASE_IN)
			tw.tween_property(t, "scale", Vector3(0.02, 2.2, 0.02), 0.35).set_delay(1.25)
			tw.tween_callback(t.queue_free)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.05, 0), 5.0, Color(1.0, 0.8, 0.97), c1, false, {"density": 0.8, "gain": 1.6}), 2.8, 0.08, 0.04, 0.45, true)
			for k in 3:
				var a := k * TAU / 3.0 + 0.5
				var s := _ribbon(g, _bend(Vector3.ZERO, Vector3(cos(a) * 1.8, 4.6, sin(a) * 1.8), Vector3(cos(a) * 3.6, 0.0, sin(a) * 3.6)), 0.30, Color(1.0, 0.8, 0.97), c1 if k % 2 else c2, {"rag": 0.7, "density": 0.4})
				_draw_on(s, 0.25, 0.08)
				_live_for(s, 0.7, 0.08)
			_wave(g, Vector3(0, 0.08, 0), 6.0, Color(1.0, 0.8, 0.97), c1, 0.6, 0.08)
			_wave(g, Vector3(0, 0.10, 0), 4.2, Color(0.9, 0.8, 1.0), c2, 0.7, 0.2)
			_specks(g, Color(1.0, 0.45, 0.80), 34, 0.14, Vector2(3, 10), {"to": c2, "spread": 45.0, "gravity": Vector3(0, -5, 0), "life": 1.1})
			_dust(g, 18, 1.8, 7.0, 1.0)
		"narayanastra":
			_wave(n, Vector3.ZERO, 1.8, PALE_GOLD, Color(0.25, 0.45, 1.0), 0.4, 0.0, true)
			_slash(n, 1.3, randf() * TAU, PALE_GOLD, GOLD)
			var d := _disc(n, CHAKRA, Vector3.ZERO, 0.6, PALE_GOLD, GOLD, true, {"spin": -20.0})
			_live_for(d, 0.35, 0.0, 0.02, 0.7)
			_grow(d, Vector3.ONE * 0.6, Vector3.ONE * 1.5, 0.35)
			_specks(n, PALE_GOLD, 12, 0.10, Vector2(3, 7), {"to": Color(0.3, 0.5, 1.0), "gravity": Vector3(0, -6, 0), "life": 0.6})
			_live_for(_disc(g, LOTUS, Vector3(0, 0.05, 0), 1.6, Color(0.75, 0.9, 1.0), Color(0.18, 0.38, 0.95)), 0.9, 0.0, 0.1)
		"vajrastra":
			# One great hammer blow; armour bursts into golden splinters.
			_bolt(g, Vector3(randf_range(-2, 2), 24, 0), Vector3(0, 0.05, 0), 0.42, Color.WHITE, c1, 3, 0.0, 6, 0.9)
			var v := _put(n, vajra(), _spirit(Color.WHITE, c2, 0.8, {"gain": 1.5}))
			_live_for(v, 0.5, 0.0, 0.02, 0.6)
			_grow(v, Vector3.ONE * 1.4, Vector3.ONE * 2.8, 0.45)
			for k in 2:
				_wave(n, Vector3.ZERO, 2.6 + k * 1.2, Color.WHITE, c2 if k else c1, 0.4, k * 0.08, true)
			_wave(g, Vector3(0, 0.08, 0), 4.4, Color.WHITE, c1, 0.5)
			_stones(n, 26, 9.0, Color(0.95, 0.72, 0.28), 0.12)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.4, Color.WHITE, c1, false, {"density": 0.75}), 2.2, 0.0, 0.04, 0.5, true)
			_dust(g, 14, 1.4, 6.0, 0.8)
		"vayavyastra":
			# A whirlwind stands there and lifts what it can.
			for k in 2:
				var f := _funnel(g, 0.5 + k * 0.4, 0.9 + k * 0.5, 2.9 + k * 0.7, 7.0, c2, c1 if k else DUST.lightened(0.35), {"density": 0.6 - k * 0.2, "gain": 0.60, "whirl": 2.4 - k * 0.8, "bands": 4.0 + k, "sway": 0.35, "solid": 0.35 - k * 0.3})
				_live_for(f, 1.8, 0.0, 0.1, 0.4)
				_grow(f, Vector3(0.4, 0.2, 0.4), Vector3.ONE, 0.45)
			_specks(g, Color(DUST.lightened(0.1), 0.55), 36, 1.5, Vector2(1.5, 4.5), {"mix": true, "ring": 1.6, "spread": 35.0, "tangent": 16.0, "gravity": Vector3(0, 1.5, 0), "life": 1.6, "burst": 0.4, "grow": 1.6})
			_specks(g, Color(0.45, 0.50, 0.18), 24, 0.16, Vector2(3, 6), {"mix": true, "picture": _petal(), "ring": 1.4, "spread": 25.0, "tangent": 20.0, "gravity": Vector3(0, 0.5, 0), "life": 1.6, "burst": 0.4, "grow": 0.9})
			_wave(g, Vector3(0, 0.08, 0), 5.2, c2, c1, 0.6)
			_stones(g, 12, 9.0)
		"garudastra":
			# Talons: three slashes, and feathers.
			for k in 3:
				_slash(n, 1.5, 0.75, PALE_GOLD, c1, k * 0.04, (k - 1) * 0.42)
			_specks(n, Color(1.0, 0.80, 0.38), 16, 0.24, Vector2(1.5, 5.0), {"mix": true, "picture": _petal(), "gravity": Vector3(0, -2.0, 0), "drag": 2.5, "life": 1.5, "grow": 0.9})
			_live_for(_disc(n, GLOW, Vector3.ZERO, 0.9, PALE_GOLD, GOLD, true, {"gain": 0.6}), 0.25, 0.0, 0.05, 0.8)
		"suryastra":
			# Noon breaks open.
			var s := _disc(n, SUN, Vector3.ZERO, 1.0, Color(1.0, 0.98, 0.82), Color(1.0, 0.52, 0.10), true, {"spin": 0.8, "gain": 0.95})
			_live_for(s, 0.9, 0.0, 0.03, 0.6)
			_grow(s, Vector3.ONE * 0.8, Vector3.ONE * 3.8, 0.5)
			for k in 10:
				var a := k * TAU / 10.0 + 0.15
				var way := Vector3(cos(a), 0.35 + 0.35 * (k % 2), sin(a))
				var r := _ribbon(n, PackedVector3Array([way * 0.4, way * 2.2, way * 4.4]), 0.16, PALE_GOLD, c1, {"rag": 0.3})
				_draw_on(r, 0.18)
				_live_for(r, 0.6)
			_wave(g, Vector3(0, 0.08, 0), 4.4, PALE_GOLD, c1, 0.6)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.4, EMBER, c1, false, {"density": 0.85}), 2.8, 0.0, 0.04, 0.4, true)
			for k in 5:
				var a := k * TAU / 5.0
				_live_for(_flame(g, Vector3(cos(a), 0, sin(a)) * 1.7, Vector2(0.8, 1.2)), 1.9, 0.1, 0.1, 0.4)
		"parvatastra":
			# Stone breaks out of the ground around each boulder.
			_dust(g, 14, 2.0, 5.5, 0.7)
			_stones(g, 12, 8.0, Color(0.42, 0.32, 0.22), 0.17)
			_wave(g, Vector3(0, 0.07, 0), 2.8, c2, c1, 0.45)
			for k in 4:
				var a := k * TAU / 4.0 + randf()
				var out := Vector3(cos(a), 0, sin(a))
				var r := _rock(g, out * 0.8 + Vector3(0, -0.9, 0), 0.30, Vector3(0, a, 0))
				r.scale = Vector3(0.20, 0.62, 0.20)
				r.rotation = Vector3(out.z * 0.55, a, -out.x * 0.55)
				var tw := r.create_tween()
				tw.tween_property(r, "position:y", 0.0, 0.10).set_ease(Tween.EASE_OUT)
				tw.tween_interval(1.4)
				tw.tween_property(r, "position:y", -1.4, 0.7).set_ease(Tween.EASE_IN)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 2.4, c2.darkened(0.3), Color(0.10, 0.07, 0.05), false, {"density": 0.8, "gain": 0.6}), 2.4, 0.0, 0.05, 0.4, true)
		"sammohanastra":
			# The world turns for whoever was hit.
			var s := _disc(n, SPIRAL, Vector3(0, 0.5, 0), 1.8, Color(1.0, 0.88, 0.97), c1, true, {"density": 0.25, "gain": 0.95})
			_live_for(s, 1.7, 0.0, 0.1, 0.4)
			_grow(s, Vector3.ONE * 0.3, Vector3.ONE * 1.8, 0.4)
			var l := _disc(g, LOTUS, Vector3(0, 0.06, 0), 2.9, Color(1.0, 0.90, 0.98), c1, false, {"spin": 0.9, "density": 0.45})
			_live_for(l, 2.4, 0.0, 0.08)
			_grow(l, Vector3.ONE * 0.4, Vector3.ONE * 2.9, 0.4)
			_specks(g, Color(0.90, 0.50, 0.85, 0.32), 20, 1.6, Vector2(0.3, 1.2), {"mix": true, "ring": 1.4, "gravity": Vector3(0, 0.4, 0), "life": 2.0, "grow": 1.7})
			_specks(g, Color(1.0, 0.70, 0.92), 30, 0.18, Vector2(0.5, 2.2), {"mix": true, "picture": _petal(), "ring": 1.6, "tall": 2.4, "tangent": 4.0, "gravity": Vector3(0, -0.6, 0), "life": 2.2, "burst": 0.5, "grow": 0.9})
		"bhargavastra":
			_specks(n, Color(EMBER, 1.0), 9, 0.12, Vector2(2, 6), {"to": c1, "spread": 70.0, "gravity": Vector3(0, -8, 0), "life": 0.5})
			_live_for(_flame(g, Vector3.ZERO, Vector2(1.0, 1.7), EMBER, c1), 0.8, 0.0, 0.08, 0.5)
			_wave(g, Vector3(0, 0.07, 0), 1.5, EMBER, c1, 0.3)
		"vasavishakti":
			# It goes straight through and out the other side.
			n.look_at(pos + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
			var through := _ribbon(n, PackedVector3Array([Vector3(0, 0, 5), Vector3(0, 0, 0), Vector3(0, 0, -9)]), 0.5, Color.WHITE, c1, {"rag": 0.15, "gain": 1.7})
			_draw_on(through, 0.07)
			_live_for(through, 0.45, 0.0, 0.05, 0.7)
			_live_for(_disc(n, FLARE, Vector3.ZERO, 3.8, Color.WHITE, c1, true, {"gain": 0.8}), 0.45, 0.0, 0.04, 0.8)
			for k in 3:
				_wave(n, Vector3(0, 0, -1.6 * k), 3.2 - k * 0.8, PALE_GOLD, c1 if k else GOLD, 0.40, k * 0.06).rotation.x = PI * 0.5
			for k in 6:
				_bolt(n, Vector3.ZERO, Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * 3.0, 0.07, Color.WHITE, c1, 3, k * 0.04, 1, 0.35)
			_specks(n, c2, 34, 0.11, Vector2(5, 15), {"dir": Vector3(0, 0, -1), "spread": 32.0, "local": true, "life": 0.7})
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.0, Color.WHITE, c1, false, {"density": 0.75}), 2.4, 0.0, 0.04, 0.5, true)
		"brahmashirsha":
			# Each head goes up in a ball of fire and black smoke.
			var ball := _put(g, _ball(), _spirit(EMBER, c1, 0.1, {"gain": 1.4}))
			_live_for(ball, 0.5, 0.0, 0.04, 0.8)
			_grow(ball, Vector3.ONE * 0.5, Vector3.ONE * 3.2, 0.42)
			for k in 2:
				var f := _flame(g, Vector3(0, -0.1, 0), Vector2(3.6 - k * 1.2, 5.4 - k * 1.2), EMBER, c1, {"smoky": 0.9, "density": 0.6, "speed": 1.4})
				_live_for(f, 1.5, k * 0.05, 0.07, 0.5)
				_grow(f, Vector3(1.8, 0.8, 1.8), f.scale, 0.3, k * 0.05)
			_specks(g, Color(0.14, 0.09, 0.08, 0.6), 14, 2.2, Vector2(1.5, 4.0), {"mix": true, "spread": 40.0, "gravity": Vector3(0, 1.5, 0), "drag": 1.5, "life": 1.8, "grow": 2.0})
			_specks(g, Color(EMBER, 1.0), 22, 0.14, Vector2(4, 11), {"to": c1, "spread": 60.0, "gravity": Vector3(0, -8, 0)})
			_wave(g, Vector3(0, 0.08, 0), 4.6, EMBER, c1, 0.55)
			_live_for(_disc(g, CRACKS, Vector3(0, 0.04, 0), 3.4, EMBER, c1, false, {"density": 0.85}), 2.6, 0.0, 0.04, 0.4, true)
		_:
			_specks(n, c1, 12, 0.10, Vector2(2, 6), {"gravity": Vector3(0, -8, 0), "life": 0.45})


static func _ball() -> Mesh:
	if not _meshes.has("ball"):
		var b := SphereMesh.new()
		b.radius = 1.0
		b.height = 2.0
		b.radial_segments = 24
		b.rings = 12
		_meshes["ball"] = b
	return _meshes["ball"]


## A curved cut in the plane facing the way the shot came from.
static func _slash(n: Node3D, size: float, angle: float, hot: Color, body: Color, delay := 0.0, aside := 0.0) -> void:
	var pts := PackedVector3Array()
	for i in 13:
		var a := lerpf(-1.1, 1.1, i / 12.0)
		pts.append(Vector3(sin(a), cos(a) * 0.5 - 0.35 + aside, 0).rotated(Vector3.BACK, angle) * size)
	var r := _ribbon(n, pts, 0.16, hot, body, {"rag": 0.15, "gain": 1.6})
	_draw_on(r, 0.09, delay)
	_live_for(r, 0.40, delay)


## Phones compile a shader the first time it is drawn, which would freeze the first cast of a fight.
## Draws one speck with each during the opening frames, and builds the bodies the astras will need.
static func _small(n: Node3D) -> Node3D:
	n.scale = Vector3.ONE * 0.002
	return n


static func warm_up(camera: Camera3D, astra_ids: Array) -> void:
	var n := Node3D.new()
	n.position = Vector3(0, 0, -2.0)
	camera.add_child(n)
	for kind in ["ribbon", "disc", "flame", "funnel", "spirit", "water", "face", "path"]:
		_put(n, _quad(), _mat(kind, {"gain": 0.01})).scale = Vector3.ONE * 0.002
	_specks(n, Color(1, 1, 1, 0.01), 1, 0.002, Vector2.ZERO, {"mix": true})
	_specks(n, Color(1, 1, 1, 0.01), 1, 0.002, Vector2.ZERO)
	for id: String in astra_ids:
		var shaft := HeroRig.astra_arrow(id)
		if shaft:
			n.add_child(_small(shaft))
		match id:
			"nagastra": serpent(); _serpent_coil(0.0); _serpent_coil(PI)
			"garudastra": eagle(); eagle(false)
			"pashupatastra": trident()
			"vajrastra": vajra()
			"bhargavastra": axe()
			"vasavishakti": spear(); n.add_child(_small(WarGear.lit("shakti_spear", GOLD)))
			"varunastra": water_wave()
			"sammohanastra", "vayavyastra": _petal()
			"parvatastra": _rock(n, Vector3.ZERO, 0.001)
	var tw := n.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(n.queue_free)


## The whole astra in one go, for the menus: a harmless shot from `caster` to `to`.
static func preview(id: String, stage: Node3D, caster: Node3D, to: Vector3) -> void:
	var gs := stage.get_node("/root/GameState")
	var ad: Dictionary = gs.get_astra(id)
	var wind := AstraGestures.windup(id)
	charge(id, caster, wind)
	var tw := stage.create_tween()
	tw.tween_interval(wind)
	tw.tween_callback(func() -> void:
		var from := caster.global_position + Vector3(0, 1.48, 0) + (to - caster.global_position).normalized() * 0.85
		var aim := to + Vector3(0, 1.3, 0)
		loose(id, stage, from, (aim - from).normalized())
		var sky := int(ad.get("sky_count", 0))
		if sky > 0:
			mark(id, stage, to, float(ad["sky_radius"]) + 1.4, 1.4)
		for i in maxi(sky, int(ad.get("volley_count", 1))):
			var a := from
			var b := aim
			var wait := 0.0
			if sky > 0:
				var ang := i * 2.39996
				b = Vector3(to.x, 0.05, to.z) + Vector3(cos(ang), 0, sin(ang)) * float(ad["sky_radius"]) * 0.8 * sqrt(float(i) / maxf(1.0, sky - 1.0))
				a = b + Vector3(3, 24, 2)
				wait = 0.35 + float(ad["sky_interval"]) * i
			elif int(ad.get("volley_count", 1)) > 1:
				b = from + (aim - from).rotated(Vector3.UP, (i - (int(ad["volley_count"]) - 1) * 0.5) * 0.11)
			_dummy(id, stage, a, b, float(ad["speed"]), wait, ad))


static func _dummy(id: String, stage: Node3D, a: Vector3, b: Vector3, speed: float, wait: float, ad: Dictionary) -> void:
	var p := Node3D.new()
	stage.add_child(p)
	p.global_position = a
	var dir := (b - a).normalized()
	p.look_at(b, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	p.visible = wait <= 0.0
	if str(ad.get("visual", "")) == "boulder":
		_rock(p, Vector3.ZERO, 0.62)
	else:
		var shaft := HeroRig.astra_arrow(id)
		if shaft:
			shaft.scale = Vector3.ONE * HeroRig.IN_FLIGHT.get(id, 1.35)
			p.add_child(shaft)
	var ground := dress(id, p, false)
	if ground:
		ground.position = p.to_local(Vector3(a.x, 0, a.z))
		ground.rotation = Vector3.ZERO
	var tw := p.create_tween()
	if wait > 0.0:
		tw.tween_interval(wait)
		tw.tween_callback(p.show)
	tw.tween_property(p, "global_position", b, a.distance_to(b) / speed)
	tw.tween_callback(func() -> void:
		impact(id, stage, b, dir)
		p.queue_free())
