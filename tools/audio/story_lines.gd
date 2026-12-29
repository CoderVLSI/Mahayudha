extends SceneTree
## Prints every spoken line of the war as JSON, for story_voices.py.

func _init() -> void:
	run.call_deferred()


func run() -> void:
	var war := root.get_node("Campaign")
	var out: Array = []
	for d in WarDays.DAYS.size():
		var c: Dictionary = WarDays.DAYS[d]
		var lines: Array = c["before"].duplicate()
		for b: Dictionary in c["battles"]:
			lines += b.get("lead", [])
		for l: Array in lines + c["after"]:
			var words := WarDays.heard(l, war.verse_at(l[1])["en"] if l[0] == "@" else "")
			var who := WarDays.verse_voice(l[1]) if l[0] == "@" else String(l[0])
			out.append({"day": d + 1, "ref": l[1] if l[0] == "@" else "", "who": who, "words": words, "file": WarDays.voice_file(who, words)})
	print("LINES " + JSON.stringify(out))
	quit()
