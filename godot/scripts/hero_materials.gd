class_name HeroMaterials
extends RefCounted
## Materials for the rigged heroes. The GLBs carry no textures: body, face and
## quiver looks are built here; plain metals and gems keep their GLB values.

const TEX := "res://assets/textures/heroes/"
const HEROES := ["arjuna", "karna", "bhishmacharya", "dronacharya", "kripacharya", "ashwatthama", "bhima", "duryodhana"]
## Stand-ins borrow these texture sets; only their body colour map is their own.
## The story's people carry their paint in vertex colours, and metallic and roughness in UV (tools/characters/fit_story.py).
const PAINTED := ["krishna", "abhimanyu", "yudhishthira", "nakula", "sahadeva", "sanjaya", "dhritarashtra", "iravan", "uttara", "yuyutsu", "chekitana",
	"dhrishtadyumna", "dushasana", "jayadratha", "shalya", "ghatotkacha", "satyaki", "shikhandi", "shakuni", "vikarna", "bhagadatta", "drupada", "virata", "kritavarma", "bhurishravas",
	"bahlika", "susharma", "alambusha", "prativindhya", "sutasoma", "shrutakarma", "shatanika", "shrutasena", "bhima", "duryodhana"]
const BORROWS := {"bhima": "ashwatthama", "duryodhana": "karna"}
## Albedo multipliers. Bhishma's near-white outfit is held back so sunlight does not clip it.
const BODY_TINT := {"bhishmacharya": Color(0.66, 0.67, 0.70)}
const FACE_TINT := {"bhishmacharya": Color(0.80, 0.79, 0.79), "dronacharya": Color(0.90, 0.89, 0.88)}
const FLASHING := ["w_body", "w_face"]

static var _cache: Dictionary = {}
static var _ramp: ImageTexture = null  # red grows with U, green with V


static func tex(tex_name: String) -> Texture2D:
	for ext in [".png", ".jpg"]:
		var p: String = TEX + tex_name + ext
		if ResourceLoader.exists(p):
			return load(p)
	push_warning("HeroMaterials: missing texture " + tex_name)
	return null


static func _plain(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


static func _textured(base: String, normal: String, color := Color.WHITE, rough := 1.0) -> StandardMaterial3D:
	var m := _plain(color, 0.0, rough)
	m.albedo_texture = tex(base)
	if not normal.is_empty():
		m.normal_enabled = true
		m.normal_texture = tex(normal)
	return m


## surface name -> Material. Shared between heroes of the same kind, except the
## body and face, which carry a per-instance hit flash.
static func build(hero: String) -> Dictionary:
	if not HEROES.has(hero) and not PAINTED.has(hero):
		hero = "arjuna"
	if not _cache.has(hero):
		_cache[hero] = _build(hero)
	var set_: Dictionary = (_cache[hero] as Dictionary).duplicate()
	for k in FLASHING:
		set_[k] = (set_[k] as Material).duplicate()
	return set_


static func _build(hero: String) -> Dictionary:
	if PAINTED.has(hero):
		var look := _shared()
		for k in FLASHING:
			look[k] = _flashing(_painted())
		return look
	var from: String = hero if ResourceLoader.exists(TEX + hero + "_face.jpg") else BORROWS.get(hero, hero)
	var body := _textured(hero + "_body", from + "_body_n", BODY_TINT.get(hero, Color.WHITE))
	body.normal_scale = 0.9
	body.metallic = 1.0
	body.metallic_specular = 0.42
	var orm := tex(from + "_body_orm")
	body.metallic_texture = orm
	body.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	body.roughness_texture = orm
	body.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	var out := _shared()
	out["w_body"] = _flashing(body)
	var face := _textured(from + "_face", "", FACE_TINT.get(hero, Color.WHITE), 0.61)
	face.metallic_specular = 0.42
	out["w_face"] = _flashing(face)
	return out


static func _flashing(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.32, 0.18)
	m.emission_energy_multiplier = 0.0
	return m


static func _painted() -> StandardMaterial3D:
	var m := _plain(Color.WHITE, 1.0, 1.0)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic_specular = 0.42
	if _ramp == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for x in 64:
			for y in 64:
				img.set_pixel(x, y, Color(x / 63.0, y / 63.0, 0.0))
		_ramp = ImageTexture.create_from_image(img)
	m.metallic_texture = _ramp
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = _ramp
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return m


## Quiver and arrows: the same for everyone.
static func _shared() -> Dictionary:
	var out := {}
	out["leather"] = _textured("leather", "leather_n", Color.WHITE, 0.62)
	out["wood"] = _textured("wood", "wood_n", Color(0.42, 0.22, 0.10), 0.42)
	for k in ["gold_plain", "gold_border", "gold_filigree"]:
		out[k] = _plain(Color(0.71, 0.385, 0.102), 0.8, 0.32)
	var feather := _plain(Color(0.86, 0.82, 0.74), 0.0, 0.85)
	feather.cull_mode = BaseMaterial3D.CULL_DISABLED
	out["feather"] = feather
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
