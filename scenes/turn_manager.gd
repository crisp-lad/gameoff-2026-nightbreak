## Owns whose turn it is. Turns alternate between the player and the monster:
## ending one side's turn resolves its combat, then starts the other side's.
## The shift changes at the end of the monster's turn, before the player's
## turn starts, so each round is played in one shift.
##
## The flow is one coroutine (end_turn()) rather than a state machine: the
## steps always run in the same order and nobody acts in between, so the
## order reads top to bottom. A guard flag covers the one state in between.
class_name TurnManager extends Node

## Resolves the attacks at the end of each turn. Set in the scene. Without
## one, turns end right away with no combat.
@export var combat : Combat

## The side whose turn it is. Only meaningful once start() was called. While
## a turn is ending it is still the ending side.
var current_side : Side.Type = Side.Type.PLAYER

# True from end_turn() until the next turn starts, while combat and the shift
# resolve.
var _ending := false

## Starts the first turn, `side`'s. Call it after EventBus.game_started has
## been emitted, so everything set up on game start (e.g. the deck shuffle)
## is done before the first turn draws cards.
func start(side: Side.Type) -> void:
	current_side = side
	EventBus.turn_started.emit(current_side)

## Ends `side`'s turn: emits turn_ended, so nothing more can be played, then
## resolves combat (await-ed, it is animated), then, after the monster's turn,
## changes the shift, and starts the other side's turn. A coroutine; await it
## to continue once the next turn has started. Ending a turn that isn't
## running (the wrong side, or one already ending) is an error and does
## nothing.
func end_turn(side: Side.Type) -> void:
	if side != current_side:
		push_error("TurnManager: can't end %s's turn, it's %s's turn." % [Side.Type.keys()[side], Side.Type.keys()[current_side]])
		return
	if _ending:
		push_error("TurnManager: can't end %s's turn, it is already ending." % Side.Type.keys()[side])
		return
	_ending = true
	EventBus.turn_ended.emit(side)
	if combat != null:
		await combat.resolve(side)
	if side == Side.Type.MONSTER:
		var token := ShiftToken.get_shift_token()
		if token != null:
			token.toggle()
	current_side = Side.opposite(side)
	_ending = false
	EventBus.turn_started.emit(current_side)
