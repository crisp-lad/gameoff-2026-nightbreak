## Which of the player's actions their input may take now. Every action is
## allowed unless something locks it: the tutorial (Tutorial) locks the ones
## its current step doesn't ask for, so the player can't stray from it.
## Only the player's input checks it: dropping a card in the row
## (Hand.drop_card()), discarding (Hand.can_discard()), holding a creature
## back (PlayArea.can_hold_back()) and the End Turn button (EndTurnButton).
## TurnManager.end_turn() doesn't, so the simulator and the tests, which
## leave every action allowed, are never stopped by it.
##
## Static, so it outlives the scene: whoever locks actions allows them all
## again when it leaves (allow_all()). Each change is announced on
## EventBus.player_actions_changed.
class_name PlayerActions extends RefCounted

enum Action { PLAY, DISCARD, HOLD_BACK, END_TURN }

static var _locked : Array[Action] = []

## True if the player's input may take `action` now.
static func allows(action: Action) -> bool:
	return not _locked.has(action)

## Allows only `actions`, locking every other one.
static func allow_only(actions: Array[Action]) -> void:
	_locked.clear()
	for action : Action in Action.values():
		if not actions.has(action):
			_locked.append(action)
	EventBus.player_actions_changed.emit()

## Allows every action again.
static func allow_all() -> void:
	var all : Array[Action] = []
	all.assign(Action.values())
	allow_only(all)
