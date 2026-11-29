## The player's progress over every run, and what it has unlocked (Unlock):
## how many runs they played, monsters they defeated and times they defeated
## the boss, counted by RunManager. Saved to `path` as a ConfigFile, apart
## from the options (Settings), and loaded the first time it is used
## (load_saved()).
##
## - A run counts as played when the player first loses a fight of it, or
##   defeats the boss (RunManager, Run.counted): retrying a lost fight, or
##   abandoning a run before losing, doesn't count it again or at all.
## - A monster counts as defeated when the player moves on after the win
##   (RunManager.continue_run()), so quitting on the win screen and winning
##   the fight again doesn't count it twice; the boss when it is defeated.
## - A monster counts as fought when a fight against it starts
##   (RunManager, EventBus.game_started), won, lost or left; the card gallery
##   (CardGallery) shows only the monsters fought (has_fought()), the others
##   face down.
## - The tutorial's run never counts.
##
## Each time a counter changes, every Unlock in UNLOCK_DIR whose condition
## it now meets is reached for good: its id joins `unlocked`, so raising an
## unlock's threshold later never locks it again. It also joins
## `unannounced`, until the game has told the player
## (take_announcements(): GameOverDialog right away, or MainMenu, e.g.
## after a boss defeat, which rolls the credits instead).
##
## Only the game itself saves (`saving`): the tests and tools run as `-s`
## scripts and start from nothing, unlocked, as GameTest.clean_up() puts it
## back after each test (reset()).
class_name Progress extends RefCounted

const PATH := "user://progress.cfg"
const SECTION := "progress"
## Every unlock of the game, one file each.
const UNLOCK_DIR := "res://run/unlocks"

## Whether progress is loaded and saved: on only in the game itself (like
## Settings.saving). Tests of saving turn it on, with `path` in a folder of
## their own.
static var saving := (Engine.get_main_loop() as SceneTree).get_script() == null
static var path := PATH
static var runs_played := 0
static var monsters_defeated := 0
static var bosses_defeated := 0
## The ids (monster_id()) of the monsters fought, in the order first fought.
static var monsters_fought : Array[String] = []
## The ids (Unlock.get_id()) of the unlocks reached.
static var unlocked : Array[String] = []
## The ids of the unlocks reached that the player wasn't told of yet.
static var unannounced : Array[String] = []

# Whether load_saved() has run.
static var _loaded := false
# Every unlock (get_unlocks()), loaded from UNLOCK_DIR on first use unless a
# test set them (set_unlocks()).
static var _unlocks : Array[Unlock] = []
static var _unlocks_loaded := false

# --- Saving ---

## Loads the saved progress, the first time it is called while `saving`.
## Missing or unreadable values start from nothing. Unlocks whose condition
## the loaded counters already meet (a threshold lowered since) are reached.
static func load_saved() -> void:
	if not saving or _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) == OK:
		runs_played = _read_count(file, "runs_played")
		monsters_defeated = _read_count(file, "monsters_defeated")
		bosses_defeated = _read_count(file, "bosses_defeated")
		_read_ids(file, "monsters_fought", monsters_fought)
		_read_ids(file, "unlocked", unlocked)
		_read_ids(file, "unannounced", unannounced)
	_check_unlocks()

## Saves the progress to `path`, while `saving`.
static func save() -> void:
	if not saving:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "runs_played", runs_played)
	file.set_value(SECTION, "monsters_defeated", monsters_defeated)
	file.set_value(SECTION, "bosses_defeated", bosses_defeated)
	file.set_value(SECTION, "monsters_fought", monsters_fought)
	file.set_value(SECTION, "unlocked", unlocked)
	file.set_value(SECTION, "unannounced", unannounced)
	var error := file.save(path)
	if error != OK:
		push_error("Progress: can't write %s (%s)" % [path, error_string(error)])

## Starts from nothing again, unsaved, with `path` back to PATH and the
## unlocks of UNLOCK_DIR. For tests.
static func reset() -> void:
	saving = false
	path = PATH
	_loaded = false
	runs_played = 0
	monsters_defeated = 0
	bosses_defeated = 0
	monsters_fought.clear()
	unlocked.clear()
	unannounced.clear()
	_unlocks_loaded = false

# The count saved as `key`, or 0 if there is none or it isn't a whole number.
static func _read_count(file: ConfigFile, key: String) -> int:
	var value : Variant = file.get_value(SECTION, key, 0)
	return maxi(0, value as int) if value is int else 0

# Fills `into` with the ids saved as `key`, if it is an array of strings.
static func _read_ids(file: ConfigFile, key: String, into: Array[String]) -> void:
	into.clear()
	var value : Variant = file.get_value(SECTION, key, [])
	if value is Array:
		for id : Variant in value:
			if id is String:
				into.append(id as String)

# --- Counting ---

## Counts a run as played (see the class comment), then checks the unlocks
## and saves.
static func record_run_played() -> void:
	load_saved()
	runs_played += 1
	_changed()

## Counts a monster defeated, and a boss defeated if `boss`, then checks the
## unlocks and saves.
static func record_monster_defeated(boss: bool) -> void:
	load_saved()
	monsters_defeated += 1
	if boss:
		bosses_defeated += 1
	_changed()

## Counts `monster` as fought (see the class comment) and saves, if it
## wasn't yet.
static func record_monster_fought(monster: MonsterData) -> void:
	if has_fought(monster):
		return
	monsters_fought.append(monster_id(monster))
	save()

static func _changed() -> void:
	_check_unlocks()
	save()

# Reaches every unlock whose condition the counters meet.
static func _check_unlocks() -> void:
	for unlock in get_unlocks():
		if not is_reached(unlock) and _count(unlock.condition) >= unlock.threshold:
			unlocked.append(unlock.get_id())
			unannounced.append(unlock.get_id())

static func _count(condition: Unlock.Condition) -> int:
	match condition:
		Unlock.Condition.MONSTERS_DEFEATED:
			return monsters_defeated
		Unlock.Condition.BOSSES_DEFEATED:
			return bosses_defeated
	return runs_played

# --- Monsters ---

## Whether the player fought `monster` (record_monster_fought()).
static func has_fought(monster: MonsterData) -> bool:
	load_saved()
	return monsters_fought.has(monster_id(monster))

## `monster`'s id, saved in monsters_fought: its file's name, so it survives
## the pool folder moving.
static func monster_id(monster: MonsterData) -> String:
	return monster.resource_path.get_file().get_basename()

# --- Unlocks ---

## Every unlock of the game (UNLOCK_DIR).
static func get_unlocks() -> Array[Unlock]:
	if not _unlocks_loaded:
		_unlocks.assign(ResourceFolder.load_all(UNLOCK_DIR).filter(
				func(resource: Resource) -> bool: return resource is Unlock))
		_unlocks_loaded = true
	return _unlocks

## Replaces the game's unlocks with `unlocks`, until reset(). For tests.
static func set_unlocks(unlocks: Array[Unlock]) -> void:
	_unlocks.assign(unlocks)
	_unlocks_loaded = true

## Whether `unlock` was reached.
static func is_reached(unlock: Unlock) -> bool:
	load_saved()
	return unlocked.has(unlock.get_id())

## Whether an unlock reached turns `feature` on.
static func has_feature(feature: Unlock.Feature) -> bool:
	return get_unlocks().any(func(unlock: Unlock) -> bool:
		return unlock.feature == feature and is_reached(unlock))

## The unlocks not reached yet that hold cards, whose cards no run offers
## (get_available()).
static func get_locked_card_unlocks() -> Array[Unlock]:
	var locked : Array[Unlock] = []
	locked.assign(get_unlocks().filter(func(unlock: Unlock) -> bool:
		return not unlock.cards.is_empty() and not is_reached(unlock)))
	return locked

## The cards of `pool` the player can get: those of no unlock not reached
## yet (get_locked_card_unlocks()).
static func get_available(pool: Array[CardData]) -> Array[CardData]:
	var locked : Array[CardData] = []
	for unlock in get_locked_card_unlocks():
		locked.append_array(unlock.cards)
	var available : Array[CardData] = []
	available.assign(pool.filter(func(card: CardData) -> bool: return not locked.has(card)))
	return available

## The unlocks reached that the player wasn't told of yet, in the order
## reached. They count as told from now on (saved).
static func take_announcements() -> Array[Unlock]:
	load_saved()
	var announced : Array[Unlock] = []
	for id in unannounced:
		for unlock in get_unlocks():
			if unlock.get_id() == id:
				announced.append(unlock)
	if not unannounced.is_empty():
		unannounced.clear()
		save()
	return announced
