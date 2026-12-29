extends SceneTree
## The bone table of make_soldiers.py as a texture the game can load:
## godot4 --headless --path godot --script <this file, absolute> -- <soldier_moves.bin> <bones>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var raw := FileAccess.get_file_as_bytes(a[0])
	var wide := int(a[1]) * 3
	var img := Image.create_from_data(wide, raw.size() / (wide * 8), false, Image.FORMAT_RGBAH, raw)
	print(img.get_size(), " ", ResourceSaver.save(ImageTexture.create_from_image(img), "res://assets/models/soldier_moves.res", ResourceSaver.FLAG_COMPRESS))
	quit()
