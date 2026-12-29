extends Node
## Where the player stands in the war of eighteen days, and in the Gita. Saved after every change.

var save_path := "user://campaign.cfg"
var won := 0  # days won, so also the number of the next day
var stars := {}  # day -> 1 to 3
var astras: Array = WarDays.FIRST_ASTRAS.duplicate()  # carried in the war; free duels have their own five

var playing := false  # a battle of the war is on
var choosing := false  # the astra screen was opened from the war
var day := 0
var fight := 0
var told := ""  # what the war screen has to tell next: "", "lead" or "after"
var gift := ""  # astra won with the last battle
var _worst := 3
var _losses := {}  # battle -> how often it was lost since it was last won

const CHAPTERS := [47, 72, 43, 42, 29, 47, 30, 28, 34, 42, 55, 20, 34, 27, 20, 24, 28, 78]
var chapter := 1
var verse := 1
var read := {}  # chapter -> {verse: true}
var reading := 0  # which meaning is shown
var back_to := "main_menu"  # where the Gita was opened from
var _pages := {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	won = 0
	stars = {}
	astras = WarDays.FIRST_ASTRAS.duplicate()
	chapter = 1
	verse = 1
	read = {}
	reading = 0
	var f := ConfigFile.new()
	if f.load(save_path) == OK:
		won = clampi(int(f.get_value("war", "won", 0)), 0, WarDays.DAYS.size())
		stars = f.get_value("war", "stars", {})
		var mine: Array = f.get_value("war", "astras", astras)
		var open := unlocked()
		if mine.size() == 5 and mine.all(func(a: Variant) -> bool: return open.has(a)):
			astras = mine
		chapter = clampi(int(f.get_value("gita", "chapter", 1)), 1, 18)
		verse = clampi(int(f.get_value("gita", "verse", 1)), 1, CHAPTERS[chapter - 1])
		read = f.get_value("gita", "read", {})
		reading = clampi(int(f.get_value("gita", "reading", 0)), 0, 3)
	day = mini(won, WarDays.DAYS.size() - 1)


func save_all() -> void:
	var f := ConfigFile.new()
	for k in ["won", "stars", "astras"]:
		f.set_value("war", k, get(k))
	for k in ["chapter", "verse", "read", "reading"]:
		f.set_value("gita", k, get(k))
	f.save(save_path)


# --- The war --------------------------------------------------------------------

## The battle being fought, or {} in a free duel.
func battle() -> Dictionary:
	return WarDays.DAYS[day]["battles"][fight] if playing else {}


func begin(d: int, f := 0) -> void:
	day = d
	fight = f
	if f == 0:
		_worst = 3
	told = ""
	gift = ""
	playing = true
	get_node("/root/GameState").game_mode = "solo_ai"


func foe_skill() -> float:
	var tired: float = minf(0.16, 0.04 * int(_losses.get(Vector2i(day, fight), 0)))  # a foe met again and again grows a little weaker
	return clampf(float(battle()["skill"]) + [-0.22, 0.0, 0.25][clampi(get_node("/root/GameState").difficulty, 0, 2)] - tired, 0.0, 1.0)


## How hard the foe hits: the war is kind at first, and at full strength from its middle on.
func foe_might() -> float:
	return lerpf(0.42, 0.95, clampf((foe_skill() if get_node("/root/GameState").difficulty == 1 else float(battle()["skill"])) / 0.5, 0.0, 1.0)) * [0.75, 1.0, 1.2][clampi(get_node("/root/GameState").difficulty, 0, 2)]


## Called once when a battle of the war ends. `health` is what the hero has left, 0 to 1.
func finish(victory: bool, health: float) -> void:
	var here := Vector2i(day, fight)
	if not victory:
		_losses[here] = int(_losses.get(here, 0)) + 1
		return
	_losses.erase(here)
	_worst = mini(_worst, 3 if health >= 0.6 else (2 if health >= 0.3 else 1))
	if fight + 1 < WarDays.DAYS[day]["battles"].size():
		told = "lead"
		return
	told = "after"
	stars[day] = maxi(_worst, int(stars.get(day, 0)))
	if day == won:
		won += 1
		gift = WarDays.DAYS[day]["gift"]
	save_all()


func unlocked() -> Array:
	var out := WarDays.FIRST_ASTRAS.duplicate()
	for i in won:
		if not String(WarDays.DAYS[i]["gift"]).is_empty():
			out.append(WarDays.DAYS[i]["gift"])
	return out


## The day that brings this astra, from 1; 0 if it is there from the start.
func day_of(astra: String) -> int:
	for i in WarDays.DAYS.size():
		if WarDays.DAYS[i]["gift"] == astra:
			return i + 1
	return 0


func carry(slot: int, astra: String) -> void:
	if not unlocked().has(astra):
		return
	var at := astras.find(astra)
	if at >= 0:
		astras[at] = astras[slot]
	astras[slot] = astra
	save_all()


# --- The Gita -------------------------------------------------------------------

func gita(c: int) -> Dictionary:
	if not _pages.has(c):
		_pages[c] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gita/ch%02d.json" % c))
	return _pages[c]


## "2.47"
func verse_at(ref: String) -> Dictionary:
	var p := ref.split(".")
	return gita(int(p[0]))["verses"][int(p[1]) - 1]


func open_verse(c: int, v: int) -> void:
	chapter = c
	verse = v
	mark_read(c, v)


func mark_read(c: int, v: int) -> void:
	if not read.has(c):
		read[c] = {}
	read[c][v] = true
	save_all()


func read_in(c: int) -> int:
	return read[c].size() if read.has(c) else 0


func read_total() -> int:
	var n := 0
	for c in read:
		n += read[c].size()
	return n
