extends Node

## Autoload: keeps the current Run across reloads of the game scene. Each
## game scene starts a game against the run's monster with the run's deck
## (Game), and the game over dialog moves the run on (continue_run()) or
## ends it (end_run()).
##
## It also saves the run (RunSave at `save_path`), so the player can resume
## it after quitting or a crash: a new run is saved as it starts, and the run
## is saved again each time the player moves on after a win, with the reward
## they picked. A run is saved between fights only, so a resumed run starts
## its current fight again from the beginning, with the same cards in the
## same order (seed_fight()). Quitting on the win screen before moving on
## replays the fight just won. The save is deleted as soon as a game ends the
## run (a loss, or the boss defeated), so a lost fight can't be resumed and
## played again. Only the game itself saves (`saving`): the tests and tools
## start games of their own, and must neither overwrite the player's run nor
## reseed the random numbers they seeded themselves.

## Where the run is saved.
const SAVE_PATH := "user://run_save.json"

## The current run. Null until a game asks for it (get_run()) and after the
## run ended: the next game then resumes the saved run, or starts a new
## random run if there is none.
var run : Run
## Whether runs are saved and resumed, and each fight seeded
## (seed_fight()). On only in the game itself: off when a script runs as the
## main loop (`-s`), as the tests and every tool do. Tests of saving turn it
## on, with `save_path` in a folder of their own.
var saving := false
var save_path := SAVE_PATH

# The seed of the current fight's random numbers (seed_fight()), saved with
# the run. Only used while `saving`.
var _fight_seed := 0

# --- Lifecycle ---

func _ready() -> void:
	saving = get_tree().get_script() == null
	EventBus.game_ended.connect(_on_game_ended)

# --- Run ---

## Returns the current run. If there is none, resumes the saved run
## (RunSave), or starts a new random one (Run.new_random()) and saves it.
func get_run() -> Run:
	if run != null:
		return run
	var save := RunSave.read(save_path) if saving else null
	if save != null:
		run = save.run
		_fight_seed = save.fight_seed
	else:
		run = Run.new_random()
		_save_new_fight()
	return run

## Moves the run on after a won game: on to the next monster, the boss if
## `fight_boss` (Run.can_fight_boss()), with the `reward` card the player
## picked added to the deck and the `removed` card they chose taken out of it
## (Run.advance()). Saves it, then reloads the game scene, which starts the
## next game.
func continue_run(reward: CardData = null, removed: CardData = null, fight_boss: bool = false) -> void:
	get_run().advance(reward, removed, fight_boss)
	_save_new_fight()
	get_tree().reload_current_scene()

## Ends the run, after a loss or after the boss was defeated, and reloads the
## game scene, which starts a new random run.
func end_run() -> void:
	run = null
	_clear_save()
	get_tree().reload_current_scene()

# The run ends with the game unless the player won a fight that moves it on
# (GameResult.continues_run()). The save goes now, not when the player
# leaves the game over dialog, so quitting there doesn't resume it.
func _on_game_ended(result: GameResult.Type) -> void:
	if not GameResult.continues_run(result):
		_clear_save()

# --- Saving ---

## Seeds the random numbers for the current fight from its saved seed, so a
## resumed fight deals the same cards and the monster plays the same order
## as when it first started. The game calls it before the game starts, ahead
## of the deck and monster shuffles. Does nothing unless `saving`, so seeded
## tools keep their own seed.
func seed_fight() -> void:
	if saving:
		seed(_fight_seed)

# Picks a new seed for the run's next fight and saves the run with it.
func _save_new_fight() -> void:
	if not saving:
		return
	_fight_seed = randi()
	RunSave.new(run, _fight_seed).write(save_path)

func _clear_save() -> void:
	if saving:
		RunSave.clear(save_path)
