## The saved run (RunManager): what the game needs to resume a run after the
## player quit or the game crashed, from the main menu's Continue (MainMenu). A run is saved between fights, so a
## resumed run starts again at the beginning of its current fight. That fight
## starts from `fight_seed` (RunManager.seed_fight()), so it deals the same
## cards in the same order as before, and quitting can't reroll a bad draw.
## Trying a lost fight again (RunManager.retry_fight()) keeps it too.
##
## The file is JSON. Cards and monsters are saved by UID (`uid://...`), so a
## save survives files being renamed; a file without one (e.g. a balancing
## copy) is saved by path. A save that can't be read, from an unknown
## FORMAT, or naming a card or monster that no longer loads, is ignored
## (read() returns null) and the game starts a new run.
##
## Rebuilds the Run against the game's monster pool and the cards the
## player can get (Run.MONSTER_DIR, StartingDeck.load_available_pool()),
## which are loaded from their folders and not saved: cards unlocked since
## the save was written are offered as rewards too.
class_name RunSave extends RefCounted

## The save file's layout version. Raise it when the layout changes, so
## older saves are ignored rather than misread.
const FORMAT := 1

var run : Run
## The seed of the current fight's random numbers.
var fight_seed := 0

func _init(p_run: Run, p_fight_seed: int) -> void:
	run = p_run
	fight_seed = p_fight_seed

## Writes this save to `path`, replacing any save there. Written to a
## temporary file first, then renamed over the old one, so a crash while
## writing leaves the old save whole.
func write(path: String) -> void:
	var data := {
		"format": FORMAT,
		"deck": _ids(run.deck),
		"monster": _id(run.monster),
		"defeated": _ids(run.defeated),
		"fighting_boss": run.fighting_boss,
		"counted": run.counted,
		"fight_seed": fight_seed,
	}
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("RunSave: can't write %s (%s)" % [temp_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var error := DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		push_error("RunSave: can't replace %s (%s)" % [path, error_string(error)])

## Reads the save at `path`, or returns null if there is none or it can't be
## used (see the class comment), with a warning for the latter.
static func read(path: String) -> RunSave:
	if not FileAccess.file_exists(path):
		return null
	# A JSON instance, not JSON.parse_string(), which logs an error for a
	# file that isn't JSON.
	var json := JSON.new()
	var data : Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	var save := _from_data(data as Dictionary) if data is Dictionary else null
	if save == null:
		push_warning("RunSave: ignoring the unreadable save %s" % path)
	return save

## Deletes the save at `path`, if there is one.
static func clear(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

# The save in `data`, or null if any of it is missing or doesn't load.
static func _from_data(data: Dictionary) -> RunSave:
	if data.get("format") != FORMAT:
		return null
	var deck : Array[CardData] = []
	var defeated : Array[MonsterData] = []
	var monster := _load(data.get("monster")) as MonsterData
	if monster == null or not _load_all(data.get("deck"), deck) or not _load_all(data.get("defeated"), defeated) \
			or not data.get("fighting_boss") is bool or not data.get("fight_seed") is float:
		return null
	var _run := Run.new(deck, MonsterData.load_all(Run.MONSTER_DIR), StartingDeck.load_available_pool())
	# Run.new() picked a monster of its own: the saved one replaces it.
	_run.monster = monster
	_run.defeated = defeated
	_run.fighting_boss = data["fighting_boss"]
	# Saves from before it was added have none: not counted yet.
	_run.counted = data.get("counted", false) == true
	# JSON numbers are floats; a seed fits in one exactly (randi() is 32 bits).
	return RunSave.new(_run, int(data["fight_seed"]))

# Loads each id of `ids` into `into`, a typed array, which refuses a
# resource of the wrong type. False if `ids` isn't an array or any fails.
static func _load_all(ids: Variant, into: Array) -> bool:
	if not ids is Array:
		return false
	for id : Variant in ids:
		var resource := _load(id)
		if resource == null or not is_instance_of(resource, into.get_typed_script()):
			return false
		into.append(resource)
	return true

# The resource saved as `id`, or null if it isn't a string or doesn't load.
static func _load(id: Variant) -> Resource:
	if not id is String or not ResourceLoader.exists(id as String):
		return null
	return load(id as String)

static func _ids(resources: Array) -> Array[String]:
	var ids : Array[String] = []
	for resource : Resource in resources:
		ids.append(_id(resource))
	return ids

# A resource's UID, or its path if it has none.
static func _id(resource: Resource) -> String:
	return ResourceUID.path_to_uid(resource.resource_path)
