class_name WarGear
extends RefCounted
## The owner's packs 11 to 15: elephants, horses, a royal chariot, hand weapons, the things of a war camp and the arrows of the astras.
## tools/world/fit_props.py paints them into their vertices; forward is -Z.

const PROPS := ["royal_chariot", "armoury_stand", "war_quiver", "coal_brazier", "archery_target", "nagara", "lotus_throne", "stake_barricade", "ratha_wheel"]

static var _paint: StandardMaterial3D = null
static var _coals: StandardMaterial3D = null
static var _lit := {}


## The material of anything whose colours are in its vertices.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = HeroMaterials._painted()
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED  # cloths and flags are single sheets
	return _paint


static func prop(model: String) -> Node3D:
	var n := (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	if _coals == null:
		_coals = StandardMaterial3D.new()
		_coals.vertex_color_use_as_albedo = true
		_coals.vertex_color_is_srgb = true
		_coals.emission_enabled = true
		_coals.emission = Color(1.0, 0.30, 0.05)
		_coals.emission_energy_multiplier = 1.6
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			m.set_surface_override_material(s, _coals if src and src.resource_name == "embers" else paint())
	return n


## The same with a glow of its own, for weapons in flight.
static func lit(model: String, glow: Color, energy := 0.35) -> Node3D:
	var n := prop(model)
	var key := "%s %.2f" % [glow.to_html(), energy]  # one for a whole rain of arrows
	if not _lit.has(key):
		var made := paint().duplicate() as StandardMaterial3D
		made.emission_enabled = true
		made.emission = glow
		made.emission_energy_multiplier = energy
		_lit[key] = made
	var m: StandardMaterial3D = _lit[key]
	for i: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		i.set_surface_override_material(0, m)
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Puts something into a hand. The grip lies at its origin and it points along +Y; a shield faces away from
## the back of the hand, a chariot wheel is held by its rim.
static func hold(rig: HeroRig, model: String, side := "R") -> BoneAttachment3D:
	var sk := rig.skeleton
	var rest := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b + "." + side)).origin
	var wrist: Vector3 = rest.call("hand")
	var fingers: Vector3 = (rest.call("finger3_1") - wrist).normalized()
	var across: Vector3 = rest.call("finger2_1") - rest.call("finger5_1")
	across = (across - fingers * across.dot(fingers)).normalized()
	var back := fingers.cross(across) * (1.0 if side == "R" else -1.0)
	var at: Vector3 = wrist + (rest.call("finger3_1") - wrist) * 0.92 - back * 0.036
	var b := Basis()
	match model:
		"dhal":
			b = Basis(-fingers.cross(-back).normalized(), -fingers, -back)
			at += back * 0.05
		"ratha_wheel":
			b = Basis(fingers.cross(back).normalized(), fingers, back)
			b = Basis(b.y.cross(b.z), b.y, b.z)
			at += fingers * 0.86
		_:
			var shaft := across * cos(MaceRig.GRIP_TILT) + fingers * sin(MaceRig.GRIP_TILT)
			var x := shaft.cross(back).normalized()
			b = Basis(x, shaft, x.cross(shaft))
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand." + side
	sk.add_child(hand)
	var n := prop(model)
	hand.add_child(n)
	n.transform = sk.get_bone_global_rest(sk.find_bone("hand." + side)).affine_inverse() * Transform3D(b.orthonormalized(), at)
	return hand


## The Panchajanya at Krishna's lips; HeroPoseModifier.blow brings the hands to it.
static func conch(rig: HeroRig) -> BoneAttachment3D:
	var sk := rig.skeleton
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	sk.add_child(head)
	var n := prop("panchajanya")
	head.add_child(n)
	var out := HeroPoseModifier.LIPS_OUT
	var b := Basis(Vector3.RIGHT, out, Vector3.RIGHT.cross(out)).orthonormalized()
	n.transform = sk.get_bone_global_rest(sk.find_bone("head")).affine_inverse() * Transform3D(b.scaled(Vector3.ONE * 1.12), HeroPoseModifier.LIPS + out * 0.155)
	return head


## Mounts and gear for the ranks of an army, seen from afar: one draw call each. `men` are the army's own meshes.
static func ranks(root: Node3D, side: Vector3, behind: float, elephants: int, men: Dictionary, look: Material, rng: RandomNumberGenerator) -> void:
	var scene := (load("res://assets/models/herd.glb") as PackedScene).instantiate()
	var far := {}
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		far[String(m.name)] = m.mesh
	scene.free()
	var spots := {"war_elephant": [], "stake_barricade": [], "nagara": []}
	var riders := []
	for k in elephants:
		var p := side.rotated(Vector3.UP, (k - (elephants - 1) * 0.5) * 0.92 / elephants) * (behind + rng.randf_range(-0.5, 0.8))
		var t := Transform3D(Basis.looking_at(-p.normalized(), Vector3.UP), p)
		spots["war_elephant"].append(t)
		for x: float in [-0.42, 0.42]:
			riders.append(t * Transform3D(Basis(), Vector3(x, 3.40, rng.randf_range(-0.35, 0.05))))
	for k in 6:
		var p := side.rotated(Vector3.UP, (k - 2.5) * 0.205) * 36.6
		spots["stake_barricade"].append(Transform3D(Basis.looking_at(-p.normalized(), Vector3.UP), p))
	for k in 2:
		var p := side.rotated(Vector3.UP, (k * 2 - 1) * 0.205) * 36.9
		spots["nagara"].append(Transform3D(Basis.looking_at(-p.normalized(), Vector3.UP).scaled(Vector3.ONE * 1.25), p))
	for kind: String in spots:
		var b := WarField.block(far[kind], spots[kind], look, rng)
		b.name = kind
		root.add_child(b)
	root.add_child(WarField.block(men["archer"], riders, look, rng, WarField.SHOOT))
