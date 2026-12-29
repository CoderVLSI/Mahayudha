extends SceneTree
## godot4 --headless --path godot --script "$PWD/tools/characters/manners.gd"
## Lends Krishna's gestures (talk, bless, raise, fold) to the people who carry weapons: assets/models/manners.res

func _init() -> void:
	var who := (load("res://assets/models/krishna.glb") as PackedScene).instantiate()
	var player: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := AnimationLibrary.new()
	for m in ["talk", "bless", "raise", "fold"]:
		var a := player.get_animation(m).duplicate() as Animation
		a.loop_mode = Animation.LOOP_LINEAR
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := str(a.track_get_path(t).get_concatenated_subnames())
			if not ["spine", "neck", "head", "clavicle", "upperarm", "forearm", "hand", "finger"].any(func(u: String) -> bool: return bone.begins_with(u)):
				a.remove_track(t)
		lib.add_animation(m, a)
		print(m, " ", a.get_track_count(), " ", a.track_get_path(0))
	print(ResourceSaver.save(lib, "res://assets/models/manners.res", ResourceSaver.FLAG_COMPRESS))
	who.free()
	quit()
