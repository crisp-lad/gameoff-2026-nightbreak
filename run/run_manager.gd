extends Node

## Autoload: keeps the current Run across reloads of the game scene. Each
## game scene starts a game against the run's monster with the run's deck
## (Game), and the game over dialog moves the run on (continue_run()), ends
## it after a loss (end_run()) or fights the lost fight again
## (retry_fight()), or after the boss was defeated rolls the credits
## (win_run()). The main menu (MainMenu) starts the game: with a new
## run (open_new_run()) or the saved one (resume_saved_run(), then
## open_game()). The pause menu (PauseMenu) can start the fight again
## (retry_fight()) or a new run (open_new_run()) mid-fight.
##
## A new run, from the menu, the pause menu or after a loss
## (open_new_run()), gets a random starting deck until the deck builder is
## unlocked (Progress.has_feature()); from then on it opens the deck builder
## (DeckBuilder) instead, which asks first whether to build the deck or take
## a random one, and starts the run (open_run()).
##
## It counts the player's progress (Progress): a run as played at its
## first lost fight or the boss's defeat (Run.counted, saved with the run so
## a retried fight doesn't count it again), and a monster as defeated when
## the player moves on after the win (continue_run()), or the boss's defeat.
## It also counts each monster as fought as its fight starts
## (Progress.record_monster_fought()), for the card gallery. Never the
## tutorial's run.
##
## It also saves the run (RunSave at `save_path`), so the player can resume
## it after quitting or a crash: a new run is saved as it starts, and the run
## is saved again each time the player moves on after a win, with the reward
## they picked. A run is saved between fights only, so a resumed run starts
## its current fight again from the beginning, with the same cards in the
## same order (seed_fight()). Quitting on the win screen before moving on
## replays the fight just won. A loss keeps the save, since the player may
## try the fight again as often as they like: it is deleted only when they
## give the run up for a new one (end_run(), start_new_run() replacing it),
## or as soon as the boss is defeated, so the won game can't be resumed.
## Only the game itself saves (`saving`): the tests and tools
## start games of their own, and must neither overwrite the player's run nor
## reseed the random numbers they seeded themselves.
##
## The tutorial (Tutorial) is a run of its own (start_tutorial()), which is
## never saved and never touches the saved run: the player's run stays as it
## was, to be continued after the tutorial.

## The scene of one fight of the run (Game).
const GAME_SCENE := "res://game/game.tscn"
## Where the run is saved.
const SAVE_PATH := "user://run_save.json"

## The current run. Null until the main menu or a game asks for one, and
## after the run ended. A game started without one (the game scene run on its
## own, the tools) resumes the saved run, or starts a new random run if there
## is none (get_run()).
var run : Run
## Whether runs are saved and resumed, and each fight seeded
## (seed_fight()). On only in the game itself: off when a script runs as the
## main loop (`-s`), as the tests and every tool do. Tests of saving turn it
## on, with `save_path` in a folder of their own.
var saving := false
var save_path := SAVE_PATH
## True while the current run is the tutorial's (start_tutorial()): it isn't
## saved, and the saved run is neither replaced nor deleted. A new or
## resumed run turns it off.
var tutorial := false

# The seed of the current fight's random numbers (seed_fight()), saved with
# the run. Only used while `saving`.
var _fight_seed := 0

# --- Lifecycle ---

func _ready() -> void:
	saving = get_tree().get_script() == null
	EventBus.game_started.connect(_on_game_started)
	EventBus.game_ended.connect(_on_game_ended)

# --- Run ---

## Returns the current run. If there is none, resumes the saved run
## (resume_saved_run()), or starts a new random one (start_new_run()).
func get_run() -> Run:
	if run == null and not resume_saved_run():
		start_new_run()
	return run

## Starts a new run with the starting `deck`, or a random one if it is
## empty (Run.new_with_deck()), and saves it, replacing any saved run.
func start_new_run(deck: Array[CardData] = []) -> void:
	run = Run.new_with_deck(deck)
	tutorial = false
	_save_new_fight()

## Makes the saved run (read_save()) the current run. Returns false, leaving
## the current run as it was, if there is none.
func resume_saved_run() -> bool:
	var save := read_save()
	if save == null:
		return false
	run = save.run
	tutorial = false
	_fight_seed = save.fight_seed
	return true

## Makes `tutorial_run` the current run, the tutorial's (`tutorial`): it is
## never saved, and the saved run is kept as it is. The tutorial opens its
## own scene.
func start_tutorial(tutorial_run: Run) -> void:
	run = tutorial_run
	tutorial = true

## Whether the current run is in its boss fight (Run.is_boss_fight()). False
## with no run: it reads `run` as is, not with get_run(), which would start
## and save a run when there is none (tests).
func is_boss_fight() -> bool:
	return run != null and run.is_boss_fight()

## Switches to the game scene, which starts a game of the current run.
func open_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

## Starts a new run: opens the deck builder (DeckBuilder) once it is
## unlocked (Progress.has_feature()), else a random run (open_run()). The
## saved run is only replaced once the new run starts.
func open_new_run() -> void:
	if Progress.has_feature(Unlock.Feature.DECK_BUILDER):
		DeckBuilder.open(get_tree())
	else:
		open_run()

## Starts a new run with the starting `deck`, or a random one if it is
## empty, replacing the saved one (start_new_run()), and opens the game on
## its first fight (open_game()).
func open_run(deck: Array[CardData] = []) -> void:
	start_new_run(deck)
	open_game()

## Moves the run on after a won game: on to the next monster, the boss if
## `fight_boss` (Run.can_fight_boss()), with the `reward` card the player
## picked added to the deck and the `removed` card they chose taken out of it
## (Run.advance()). Saves it, then reloads the game scene, which starts the
## next game.
func continue_run(reward: CardData = null, removed: CardData = null, fight_boss: bool = false) -> void:
	get_run().advance(reward, removed, fight_boss)
	if not tutorial:
		Progress.record_monster_defeated(false)
	_save_new_fight()
	get_tree().reload_current_scene()

## Fights the current fight again, after a loss (GameOverDialog) or from the
## pause menu (PauseMenu): the same monster with the same deck, the run
## otherwise as it was. Its seed is kept too
## (seed_fight()), so it deals as the lost fight did, and as Continue would
## after quitting on the defeat screen. Reloads the game scene.
func retry_fight() -> void:
	get_tree().reload_current_scene()

## Ends the run after a loss and starts a new one (open_new_run()).
func end_run() -> void:
	run = null
	_clear_save()
	open_new_run()

## Ends the run after the boss was defeated, which wins the game, and rolls
## the credits (Credits), which go back to the main menu. The save is
## already gone (_on_game_ended()).
func win_run() -> void:
	run = null
	Credits.roll(get_tree(), true)

# The game reads the run before game_started (Game), so `run.monster` is the
# monster of the fight starting.
func _on_game_started() -> void:
	if not tutorial and run != null:
		Progress.record_monster_fought(run.monster)

# Defeating the boss ends the run with the game. The save goes now, not when
# the credits roll, so quitting before them doesn't resume it. A loss keeps
# it, for Retry Fight (retry_fight()), saved again if the loss counted the
# run, so it isn't counted twice. Connected before any node of the game
# scene, so the game over dialog already sees what this unlocked.
func _on_game_ended(result: GameResult.Type) -> void:
	if result == GameResult.Type.BOSS_DEFEATED:
		_clear_save()
	if tutorial or run == null:
		return
	if result == GameResult.Type.BOSS_DEFEATED:
		Progress.record_monster_defeated(true)
		_count_run()
	elif GameResult.winner(result) == Side.Type.MONSTER and _count_run():
		_write_save()

# Counts the run as played (Progress) if it wasn't yet. Returns whether it
# was counted now.
func _count_run() -> bool:
	if run.counted:
		return false
	run.counted = true
	Progress.record_run_played()
	return true

# --- Saving ---

## The saved run, or null if there is none, it can't be used (RunSave.read())
## or runs aren't saved (`saving`).
func read_save() -> RunSave:
	return RunSave.read(save_path) if saving else null

## Seeds the random numbers for the current fight from its saved seed, so a
## resumed fight deals the same cards and the monster plays the same order
## as when it first started. The game calls it before the game starts, ahead
## of the deck and monster shuffles. Does nothing unless `saving`, so seeded
## tools keep their own seed.
func seed_fight() -> void:
	if saving:
		seed(_fight_seed)

# Picks a new seed for the run's next fight and saves the run with it. Not
# the tutorial's run.
func _save_new_fight() -> void:
	if not saving or tutorial:
		return
	_fight_seed = randi()
	_write_save()

# Saves the run with the current fight's seed. Not the tutorial's run.
func _write_save() -> void:
	if saving and not tutorial:
		RunSave.new(run, _fight_seed).write(save_path)

# The tutorial ending keeps the player's saved run.
func _clear_save() -> void:
	if saving and not tutorial:
		RunSave.clear(save_path)
