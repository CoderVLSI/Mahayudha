class_name WarProps
extends RefCounted
## Things that belong to one moment of the war: Bhishma's bed, Drona's wheel, the lake, the burning camp.

const WHEEL_AT := Vector3(0, 480, 0)  # the wheel formation is a place of its own, high above the field


static func _arrows(hero: String, spots: Array[Transform3D]) -> Node3D:
	var root := Node3D.new()
	var model := (load("res://assets/models/arrow_%s.glb" % hero) as PackedScene).instantiate()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (n as MeshInstance3D).mesh
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		root.add_child(mi)
	model.free()
	return root


## Arrows standing close together, points down, that hold a man above the earth: along +Z, `high` metres.
static func arrow_bed(length: float, high: float) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10
	var spots: Array[Transform3D] = []
	for i in 78:
		var along := (float(i) / 77.0 - 0.5) * length
		var x := rng.randf_range(-0.30, 0.30) * (1.0 - 0.35 * absf(along))
		var through := i % 4 == 0  # some have gone through him
		var lean := Basis.from_euler(Vector3(-PI * 0.5 + rng.randf_range(-0.20, 0.20), 0, 0)).rotated(Vector3.FORWARD, rng.randf_range(-0.22, 0.22))
		spots.append(Transform3D(lean, Vector3(x * (0.6 if through else 1.0), high * 0.5 + (0.34 if through else -0.06) + rng.randf_range(-0.05, 0.03), along)))
	return _arrows("arjuna", spots)


static func pillow(high: float) -> Node3D:
	var spots: Array[Transform3D] = []
	for i in 3:
		spots.append(Transform3D(Basis.from_euler(Vector3(-PI * 0.5 + (i - 1) * 0.16, 0, 0)).rotated(Vector3.FORWARD, (i - 1) * 0.24), Vector3((i - 1) * 0.10, high * 0.5 + 0.06, 0)))
	return _arrows("arjuna", spots)


static func lake() -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2(17, 17)
	var n := NoiseTexture2D.new()
	n.width = 256
	n.height = 256
	n.seamless = true
	n.as_normal_map = true
	n.bump_strength = 5.0
	n.noise = FastNoiseLite.new()
	(n.noise as FastNoiseLite).frequency = 0.02
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lake.gdshader")
	m.set_shader_parameter("ripple", n)
	q.material = m
	var i := MeshInstance3D.new()
	i.mesh = q
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


## Tents on fire, seen from the middle of the field.
static func burning_camp() -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i in 7:
		var p := WarField.BLUE.rotated(Vector3.UP, (i - 3) * 0.17) * rng.randf_range(15.0, 24.0)
		var tent := (load("res://assets/models/war_tent_blue.glb") as PackedScene).instantiate() as Node3D
		root.add_child(tent)
		tent.position = p
		tent.rotation.y = rng.randf() * TAU
		tent.scale = Vector3.ONE * rng.randf_range(0.75, 1.0)
		Battlefield.dress(tent)
		for k in 4:
			var f := AstraFX._flame(root, p + Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(-0.1, 1.6), rng.randf_range(-1.8, 1.8)), Vector2(2.2, 3.8) * rng.randf_range(0.7, 1.25), AstraFX.EMBER, AstraFX.FIRE, {"smoky": 0.35, "speed": rng.randf_range(1.2, 1.8), "density": 0.6})
			f.extra_cull_margin = 8.0
		AstraFX._disc(root, AstraFX.GLOW, p + Vector3(0, 2.0, 0), 6.5, Color(1.0, 0.62, 0.26), Color(1.0, 0.25, 0.04), true, {"fade": 0.35})
	# The gate behind them, and two towers that burn like torches.
	for g: Array in [["camp_torana_blue", 29.0, 0.0], ["camp_watchtower_blue", 22.0, -9.0], ["camp_watchtower_blue", 23.0, 9.5]]:
		var n := WarGear.prop(g[0])
		root.add_child(n)
		n.position = WarField.BLUE * float(g[1]) + WarField.ALONG * float(g[2])
		n.rotation.y = atan2(WarField.BLUE.x, WarField.BLUE.z)
		if g[2] != 0.0:
			for y: float in [4.6, 7.4]:
				var f := AstraFX._flame(root, n.position + Vector3(0, y, 0), Vector2(3.4, 4.6), AstraFX.EMBER, AstraFX.FIRE, {"smoky": 0.35, "speed": 1.5, "density": 0.6})
				f.extra_cull_margin = 8.0
	for x in [-6.0, 6.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.50, 0.20)
		l.light_energy = 2.2
		l.omni_range = 19.0
		l.position = WarField.BLUE * 11.0 + WarField.ALONG * x + Vector3(0, 3.2, 0)
		root.add_child(l)
		var tw := l.create_tween().set_loops()
		tw.tween_property(l, "light_energy", 1.5, 0.17)
		tw.tween_property(l, "light_energy", 2.4, 0.23)
	return root


## The Chakravyuha: seven rings of men that turn against each other, with a gap in each, and the boy in the middle.
static func wheel() -> Node3D:
	var root := Node3D.new()
	root.name = "Wheel"
	root.position = WHEEL_AT
	var ground := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(320, 320)
	disc.material = Battlefield.surface("dirt", 13.0, Color(0.62, 0.52, 0.44))
	ground.mesh = disc
	root.add_child(ground)
	var meshes := WarField.men("soldier_kaurava")
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/army.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for ring in 7:
		var r := 8.5 + ring * 4.4
		var turn := Node3D.new()
		root.add_child(turn)
		var spots: Array[Transform3D] = []
		var files := int(TAU * r / 1.25)
		for deep in 2:
			for k in files:
				var a := TAU * k / files
				if a < 5.0 / r:  # the way in
					continue
				var p := Vector3(cos(a), 0, sin(a)) * (r + deep * 1.25 + rng.randf_range(-0.12, 0.12))
				spots.append(Transform3D(Basis.looking_at(-p.normalized() * (1.0 if ring < 2 else -1.0), Vector3.UP).scaled(Vector3.ONE * 1.12), p))
		var kind: String = ["swordsman", "guard", "archer"][ring % 3]
		if ring < 2:  # seen from close by, from the middle
			kind += "_near"
		turn.add_child(WarField.block(meshes[kind], spots, paint, rng))
		if ring % 2 == 0:
			for k in 6:
				var flag := (load("res://assets/models/banner_red.glb") as PackedScene).instantiate() as Node3D
				turn.add_child(flag)
				flag.position = Vector3(cos(TAU * k / 6.0 + 0.6), 0, sin(TAU * k / 6.0 + 0.6)) * (r + 2.4)
				Battlefield.dress(flag)
		turn.rotation.y = ring * 1.1
		var way := 1.0 if ring % 2 == 0 else -1.0
		turn.create_tween().set_loops().tween_property(turn, "rotation:y", way * TAU, 150.0 + ring * 12.0).as_relative()
	return root


## The light that left Karna's body and went into the sun.
static func soul(field: Node3D, from: Vector3, sun: Vector3) -> void:
	var n := Node3D.new()
	field.add_child(n)
	n.global_position = from
	AstraFX._disc(n, AstraFX.GLOW, Vector3.ZERO, 0.85, Color(1.0, 0.96, 0.80), Color(1.0, 0.66, 0.22), true, {"fade": 1.3})
	AstraFX._disc(n, AstraFX.FLARE, Vector3.ZERO, 1.3, Color(1.0, 0.95, 0.75), Color(1.0, 0.62, 0.20), true, {"fade": 0.8})
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.48)
	l.light_energy = 2.0
	l.omni_range = 6.0
	n.add_child(l)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", from + Vector3(0, 1.4, 0), 2.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "global_position", from + sun * 60.0, 5.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


## The two weapons of Brahma's head face each other in the sky.
static func two_fires(field: Node3D, a: Vector3, b: Vector3) -> Node3D:
	var root := Node3D.new()
	field.add_child(root)
	for s in [[a, Color(1.0, 0.86, 0.50), Color(1.0, 0.48, 0.10)], [b, Color(1.0, 0.62, 0.50), Color(0.95, 0.12, 0.05)]]:
		var n := Node3D.new()
		root.add_child(n)
		n.position = s[0]
		AstraFX._disc(n, AstraFX.GLOW, Vector3.ZERO, 5.5, s[1], s[2], true, {"fade": 1.0})
		AstraFX._disc(n, AstraFX.MANDALA, Vector3.ZERO, 3.4, s[1], s[2], true, {"fade": 1.0})
		AstraFX._disc(n, AstraFX.FLARE, Vector3.ZERO, 5.0, s[1], s[2], true, {"fade": 0.8})
		for k in 3:
			AstraFX._flame(n, Vector3(0, -1.6, 0), Vector2(5.0 - k, 7.5 - k * 1.4), s[1], s[2], {"speed": 1.7 + k * 0.3, "density": 0.5})
		var l := OmniLight3D.new()
		l.light_color = s[2]
		l.light_energy = 3.0
		l.omni_range = 22.0
		n.add_child(l)
		n.scale = Vector3.ONE * 0.05
		n.create_tween().tween_property(n, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root
