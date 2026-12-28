class_name ArrowLook
extends RefCounted
## Shared PBR materials for arrow.glb (surface names: arrow_shaft, arrow_tip, arrow_gold, arrow_feather).

static var _mats: Dictionary = {}


static func apply(root: Node) -> void:
	if _mats.is_empty():
		_build()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var key := src.resource_name.get_slice(".", 0).trim_prefix("arrow_") if src else ""
			if _mats.has(key):
				mi.set_surface_override_material(s, _mats[key])


static func _build() -> void:
	for d in [["shaft", Color(0.36, 0.20, 0.10), 0.0, 0.5], ["tip", Color(0.78, 0.80, 0.84), 1.0, 0.24], ["gold", Color(1.0, 0.70, 0.28), 1.0, 0.28], ["feather", Color(0.86, 0.82, 0.74), 0.0, 0.85], ["thread", Color(0.50, 0.05, 0.03), 0.0, 0.8]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = d[1]
		m.metallic = d[2]
		m.roughness = d[3]
		if d[0] == "feather":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[d[0]] = m
