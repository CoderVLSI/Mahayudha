class_name HeroMaterials
extends RefCounted
## Builds the shared PBR materials for the rigged heroes. The GLBs only carry
## material *names*; the actual look lives here so heroes share textures.

const TEX := "res://assets/textures/heroes/"

const LOOKS := {
	"arjuna": {"metal": Color(1.0, 0.70, 0.27), "dark": Color(0.95, 0.62, 0.22), "cuirass": "cuirass_lotus", "cloth2": "cloth_bhishmacharya", "cloth2_tint": Color(1.0, 0.86, 0.60), "cape": Color(0.42, 0.62, 1.0), "gem": Color(0.02, 0.10, 0.85), "hair": [Color(0.035, 0.024, 0.018), Color(0.17, 0.11, 0.075)], "eye": "eye_dark", "brow": "brow_heavy", "hair_tex": "hair_long"},
	"karna": {"metal": Color(1.0, 0.66, 0.20), "dark": Color(1.0, 0.60, 0.18), "cuirass": "cuirass_sun", "cloth2": "cloth_karna", "cloth2_tint": Color(1, 1, 1), "cape": Color(1.0, 0.75, 0.75), "gem": Color(0.75, 0.02, 0.02), "hair": [Color(0.028, 0.019, 0.015), Color(0.15, 0.092, 0.062)], "eye": "eye_brown", "brow": "brow_heavy", "hair_tex": "hair_long"},
	"bhishmacharya": {"metal": Color(0.86, 0.88, 0.93), "dark": Color(0.98, 0.74, 0.36), "cuirass": "cuirass_tier", "cloth2": "cloth_bhishmacharya", "cloth2_tint": Color(1, 1, 1), "cape": Color(1.0, 1.0, 1.0), "gem": Color(0.80, 0.90, 1.0), "hair": [Color(0.30, 0.30, 0.31), Color(0.74, 0.73, 0.71)], "eye": "eye_grey", "brow": "brow_soft", "hair_tex": "hair_long"},
	"dronacharya": {"metal": Color(0.84, 0.56, 0.24), "dark": Color(0.82, 0.52, 0.20), "cuirass": "cuirass_bows", "cloth2": "cloth_dronacharya", "cloth2_tint": Color(1, 1, 1), "cape": Color(1, 1, 1), "gem": Color(0.70, 0.10, 0.02), "hair": [Color(0.16, 0.155, 0.15), Color(0.62, 0.60, 0.57)], "eye": "eye_brown", "brow": "brow_soft", "hair_tex": "hair_bun"},
	"kripacharya": {"metal": Color(0.92, 0.64, 0.27), "dark": Color(0.90, 0.60, 0.22), "cuirass": "cuirass_bows", "cloth2": "cloth_kripacharya", "cloth2_tint": Color(1, 1, 1), "cape": Color(1, 1, 1), "gem": Color(0.01, 0.38, 0.14), "hair": [Color(0.055, 0.046, 0.042), Color(0.27, 0.245, 0.225)], "eye": "eye_dark", "brow": "brow_heavy", "hair_tex": "hair_bun"},
	"ashwatthama": {"metal": Color(1.0, 0.92, 0.88), "dark": Color(0.80, 0.56, 0.26), "variant": "_ox", "cuirass": "cuirass_lotus", "cloth2": "cloth_ashwatthama", "cloth2_tint": Color(0.62, 0.70, 0.72), "cape": Color(1.0, 0.92, 0.88), "gem": Color(0.90, 0.05, 0.03), "hair": [Color(0.026, 0.017, 0.013), Color(0.19, 0.105, 0.065)], "eye": "eye_brown", "brow": "brow_heavy", "hair_tex": "hair_long", "mani_uv": Vector2(0.7920, 0.5168)},
}

static var _cache: Dictionary = {}


static func tex(tex_name: String) -> Texture2D:
	for ext in [".png", ".jpg"]:
		var p: String = TEX + tex_name + ext
		if ResourceLoader.exists(p):
			return load(p)
	push_warning("HeroMaterials: missing texture " + tex_name)
	return null


static func _metal(base: String, color: Color, rough := 1.0, variant := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = tex(base + variant)
	m.normal_enabled = true
	m.normal_texture = tex(base + "_n")
	m.normal_scale = 1.0
	m.metallic = 1.0
	m.metallic_specular = 0.6
	m.roughness = rough
	var orm := tex(base + "_orm")
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.35
	return m


static func _plain(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


static func _cloth(tex_name: String, tint: Color, uv := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(tex_name)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex("cloth_n")
	m.normal_scale = 0.7
	m.roughness = 0.72
	m.metallic_specular = 0.35
	m.rim_enabled = true
	m.rim = 0.45
	m.rim_tint = 0.8
	m.uv1_scale = Vector3(uv, uv, uv)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _hair(tex_name: String, colors: Array, cutoff: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hero_hair.gdshader")
	m.set_shader_parameter("hair_tex", tex(tex_name))
	m.set_shader_parameter("root_color", colors[0])
	m.set_shader_parameter("tip_color", colors[1])
	m.set_shader_parameter("cutoff", cutoff)
	return m


static func _alpha_card(tex_name: String, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(tex_name)
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.metallic_specular = 0.1
	return m


## name -> Material for one hero. Cached, except skin which carries per-instance flash.
static func build(hero: String) -> Dictionary:
	if not LOOKS.has(hero):
		hero = "arjuna"
	if not _cache.has(hero):
		_cache[hero] = _build(hero)
	var set_: Dictionary = (_cache[hero] as Dictionary).duplicate()
	set_["skin"] = (set_["skin"] as Material).duplicate()
	return set_


static func _build(hero: String) -> Dictionary:
	var L: Dictionary = LOOKS[hero]
	var metal: Color = L["metal"]
	var trim: Color = L["dark"]
	var out := {}
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/hero_skin.gdshader")
	skin.set_shader_parameter("albedo_tex", tex("skin_" + hero))
	skin.set_shader_parameter("normal_tex", tex("skin_" + hero + "_n"))
	if hero == "dronacharya":
		skin.set_shader_parameter("tilak_uv", Vector2(0.786, 0.5168))
	if L.has("mani_uv"):
		skin.set_shader_parameter("mani_uv", L["mani_uv"])
	out["skin"] = skin
	var eye := _plain(Color(0.80, 0.78, 0.76), 0.0, 0.08)
	eye.albedo_texture = tex(L["eye"])
	eye.metallic_specular = 0.7
	out["eye"] = eye
	out["brow"] = _alpha_card(L["brow"], (L["hair"][0] as Color).lerp(L["hair"][1], 0.35))
	out["lash"] = _alpha_card("lash", Color(0.02, 0.015, 0.012))
	out["hair"] = _hair(L["hair_tex"], L["hair"], 0.40)
	out["beard"] = _hair("strands", L["hair"], 0.30)
	out["gold_filigree"] = _metal("filigree", metal, 1.0, L.get("variant", ""))
	out["gold_border"] = _metal("border", trim)
	out["cuirass"] = _metal(L["cuirass"], metal, 1.0, L.get("variant", ""))
	out["lamellar"] = _metal("lamellar", metal if not L.has("variant") else Color(0.34, 0.12, 0.09))
	out["gold_plain"] = _plain(trim, 1.0, 0.26)
	out["cloth"] = _cloth("cloth_" + hero, Color(1, 1, 1))
	out["cloth2"] = _cloth(L["cloth2"], L["cloth2_tint"])
	out["cape"] = _cloth("cloth_" + hero, L["cape"])
	var leather := _plain(Color(1, 1, 1), 0.0, 0.62)
	leather.albedo_texture = tex("leather")
	leather.normal_enabled = true
	leather.normal_texture = tex("leather_n")
	out["leather"] = leather
	var gem := _plain(L["gem"], 0.15, 0.04)
	gem.metallic_specular = 1.0
	gem.emission_enabled = true
	gem.emission = L["gem"]
	gem.emission_energy_multiplier = 0.35
	out["gem"] = gem
	var mani := _plain(Color(0.55, 0.01, 0.01), 0.0, 0.12)
	mani.metallic_specular = 0.6
	mani.emission_enabled = true
	mani.emission = Color(1.0, 0.05, 0.02)
	mani.emission_energy_multiplier = 0.9
	out["mani"] = mani
	out["braid"] = _plain((L["hair"][0] as Color).lerp(L["hair"][1], 0.28), 0.0, 0.55)
	out["beads"] = _plain(Color(0.20, 0.065, 0.030), 0.0, 0.5)
	out["pearl"] = _plain(Color(0.88, 0.80, 0.66), 0.05, 0.22)
	var wood := _plain(Color(0.42, 0.22, 0.10), 0.0, 0.42)
	wood.albedo_texture = tex("wood")
	wood.normal_enabled = true
	wood.normal_texture = tex("wood_n")
	out["wood"] = wood
	var feather := _plain(Color(0.86, 0.82, 0.74), 0.0, 0.85)
	feather.cull_mode = BaseMaterial3D.CULL_DISABLED
	out["feather"] = feather
	out["string"] = _plain(Color(0.90, 0.84, 0.70), 0.0, 0.6)
	return out


## Assign materials by surface name on every mesh under `root`.
static func apply(root: Node, hero: String) -> Dictionary:
	var mats := build(hero)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var key := src.resource_name.get_slice(".", 0) if src else ""
			if mats.has(key):
				mi.set_surface_override_material(s, mats[key])
	return mats
