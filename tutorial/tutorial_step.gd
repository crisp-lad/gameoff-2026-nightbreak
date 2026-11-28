## One window of the tutorial (Tutorial): what shows it (`trigger`), what it
## says, what it points at, and which actions the player may take once it is
## closed (`allowed`). The steps of the tutorial are listed in TutorialScript,
## built with the chained setters below, e.g.
## `TutorialStep.new(Trigger.CARD_PLAYED, "Played!", "...").allow([END_TURN]).at(Target.END_TURN)`.
class_name TutorialStep extends RefCounted

## What shows the step: an event of the game (EventBus), with `value`
## naming its side or shift.
enum Trigger {
	## The game started (EventBus.game_started).
	GAME_STARTED,
	## Right after the step before it, triggered with it.
	NEXT,
	## A side's turn started (`value`: the Side.Type).
	TURN_STARTED,
	## The player played a card.
	CARD_PLAYED,
	## The shift changed (`value`: the new Shift.Type).
	SHIFTED,
	## A monster card was revealed.
	REVEALED,
	## The player held a creature back.
	HELD_BACK,
	## The player discarded a card from their hand.
	DISCARDED,
	## The player tapped the shift token, which shows the forecast.
	FORECAST_SHOWN,
}

## What the step points at, with a ring around it (TutorialPopup).
enum Target {
	NONE,
	## The cards in the player's hand.
	HAND,
	PLAYER_ROW,
	MONSTER_ROW,
	## The monster's starting card, the monster itself.
	MONSTER_CARD,
	SHIFT_TOKEN,
	END_TURN,
	DISCARD_PILE,
}

## Where the window sits on the screen, out of the way of what it explains.
enum Place { TOP, MIDDLE, BOTTOM }

## `value` that matches any side or shift.
const ANY := -1

var trigger : Trigger
var value := ANY
var title : String
var text : String
## The actions the player may take once the step is closed, every other one
## locked (PlayerActions). Ignored if `keeps_allowed`.
var allowed : Array[PlayerActions.Action] = []
## True for a step that leaves the actions as they were (at_any_time()).
var keeps_allowed := false
## True if every action is allowed once the step is closed.
var allows_all := false
## True for a step that shows whenever its trigger first happens, wherever
## the tutorial is (e.g. the first reveal), rather than in its turn.
var any_time := false
var target := Target.NONE
var place := Place.MIDDLE
## The hand size from this step on, or 0 to leave it as it is.
var hand_size := 0
## Seconds from the trigger to the window, or below 0 for the trigger's
## (Tutorial.TRIGGER_DELAY).
var delay := -1.0

func _init(p_trigger: Trigger, p_title: String, p_text: String, p_value: int = ANY) -> void:
	trigger = p_trigger
	title = p_title
	text = p_text
	value = p_value

## True if the event `p_trigger` with `p_value` shows this step.
func matches(p_trigger: Trigger, p_value: int) -> bool:
	return trigger == p_trigger and (value == ANY or value == p_value)

## Allows only `actions` once the step is closed.
func allow(actions: Array[PlayerActions.Action]) -> TutorialStep:
	allowed = actions
	return self

## Allows every action once the step is closed.
func allow_all() -> TutorialStep:
	allows_all = true
	return self

## Shows the step whenever its trigger first happens, leaving the actions
## as they were.
func at_any_time() -> TutorialStep:
	any_time = true
	keeps_allowed = true
	return self

## Points at `p_target`, with the window at `p_place`.
func at(p_target: Target, p_place: Place = Place.MIDDLE) -> TutorialStep:
	target = p_target
	place = p_place
	return self

## Sets the hand size to `size` when the step shows.
func with_hand_size(size: int) -> TutorialStep:
	hand_size = size
	return self

## Shows the window `seconds` after the trigger.
func shown_after(seconds: float) -> TutorialStep:
	delay = seconds
	return self
