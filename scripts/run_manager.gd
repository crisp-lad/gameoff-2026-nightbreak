extends Node

## Autoload: keeps the current Run across reloads of the game scene. Each
## game scene starts a game against the run's monster with the run's deck
## (Game), and the game over dialog moves the run on (continue_run()) or
## ends it (end_run()).

## The current run. Null until a game asks for it (get_run()) and after the
## run ended: the next game then starts a new random run.
var run : Run

## Returns the current run, starting a new random one (Run.new_random()) if
## there is none.
func get_run() -> Run:
	if run == null:
		run = Run.new_random()
	return run

## Moves the run on after a won game: on to the next monster, the boss if
## `fight_boss` (Run.can_fight_boss()), with the `reward` card the player
## picked added to the deck and the `removed` card they chose taken out of it
## (Run.advance()). Then reloads the game scene, which starts the next game.
func continue_run(reward: CardData = null, removed: CardData = null, fight_boss: bool = false) -> void:
	get_run().advance(reward, removed, fight_boss)
	get_tree().reload_current_scene()

## Ends the run, after a loss or after the boss was defeated, and reloads the
## game scene, which starts a new random run.
func end_run() -> void:
	run = null
	get_tree().reload_current_scene()
