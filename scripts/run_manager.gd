extends Node

## Autoload: keeps the current Run across reloads of the game scene. Each
## game scene starts a game against the run's monster with the run's deck
## (Game), and the game over dialog moves the run on (continue_run()).

## The current run. Null until a game asks for it (get_run()) and after a
## loss: the next game then starts a new random run.
var run : Run

## Returns the current run, starting a new random one (Run.new_random()) if
## there is none.
func get_run() -> Run:
	if run == null:
		run = Run.new_random()
	return run

## Moves the run on after a game: on to the next monster if `won`, else to a
## new run. Then reloads the game scene, which starts the next game.
func continue_run(won: bool) -> void:
	if won:
		get_run().advance()
	else:
		run = null
	get_tree().reload_current_scene()
