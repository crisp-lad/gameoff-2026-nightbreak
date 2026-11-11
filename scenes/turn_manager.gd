## Owns whose turn it is. Turns alternate between the player and the monster:
## ending one side's turn starts the other side's.
class_name TurnManager extends Node

## The side whose turn it is. Only meaningful once start() was called.
var current_side : Side.Type = Side.Type.PLAYER

## Starts the first turn, `side`'s. Call it after EventBus.game_started has
## been emitted, so everything set up on game start (e.g. the deck shuffle)
## is done before the first turn draws cards.
func start(side: Side.Type) -> void:
	current_side = side
	EventBus.turn_started.emit(current_side)

## Ends `side`'s turn and starts the other side's. Ending a turn that isn't
## running (a double click, or the wrong side) is an error and does nothing.
func end_turn(side: Side.Type) -> void:
	if side != current_side:
		push_error("TurnManager: can't end %s's turn, it's %s's turn." % [Side.Type.keys()[side], Side.Type.keys()[current_side]])
		return
	EventBus.turn_ended.emit(side)
	current_side = Side.opposite(side)
	EventBus.turn_started.emit(current_side)
