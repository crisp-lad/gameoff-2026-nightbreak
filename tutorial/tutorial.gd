## Walks the player through one scripted fight (TutorialScript), with
## windows (TutorialPopup) that explain the game as it happens. Opened from
## the main menu (open()), it plays in its own scene, tutorial_game.tscn: the
## game scene (Game) with this node added, so the game itself never knows
## about the tutorial. Its _ready runs before the game's, which starts the
## game, so it sets the fight up first: one card in hand (HAND_SIZE), the
## deck dealt in its fixed order (Deck.shuffles), no fight counter, and its
## own end of the game in place of the game over dialog.
##
## Each step (TutorialStep) waits for its trigger, an event of the game, and
## only once the step before it has been triggered, except a step shown at
## any time. A step that shows right after the one before it is triggered
## with it.
## A step's window shows a moment after its trigger (TRIGGER_DELAY, so a
## drawn card has landed first), and while it shows the tree is paused, so
## nothing moves behind it, and its backdrop takes every click. From the
## moment a step is triggered until its window closes, every player action
## is locked (PlayerActions); once it closes, only the step's `allowed` ones
## are unlocked. That is how the player is kept to the script: the one card
## in hand can only be played once the window says so, the turn can only
## end once it is played, and so on. After the last step every action is
## allowed, and the player finishes the fight.
##
## When the game ends, a last window says so: after a win it goes back to
## the main menu, after a loss it offers to try again. The run is the
## tutorial's own (RunManager.start_tutorial()), which is never saved, so
## the player's saved run is kept.
class_name Tutorial extends Node

const SCENE_PATH := "res://tutorial/tutorial_game.tscn"
## The hand size the tutorial starts with, so each turn has one card to play.
const HAND_SIZE := 1
## Seconds between a step's trigger and its window, by trigger: long enough
## for a drawn card to land, a played card to settle or a revealed card to
## fly back to its place.
const TRIGGER_DELAY : Dictionary[TutorialStep.Trigger, float] = {
	TutorialStep.Trigger.GAME_STARTED: 0.6,
	TutorialStep.Trigger.NEXT: 0.0,
	TutorialStep.Trigger.TURN_STARTED: 0.9,
	TutorialStep.Trigger.CARD_PLAYED: 1.2,
	TutorialStep.Trigger.SHIFTED: 0.9,
	TutorialStep.Trigger.REVEALED: 1.5,
	TutorialStep.Trigger.HELD_BACK: 0.3,
	TutorialStep.Trigger.DISCARDED: 0.6,
	TutorialStep.Trigger.FORECAST_SHOWN: 0.4,
}
## Seconds from the game's end to its window, once the last hits have played.
const END_DELAY := 1.2
const OK_TEXT := "Got it"
const WIN_TITLE := "Tutorial complete"
const WIN_TEXT := "You defeated the monster! In a run you fight monster after monster with your" \
		+ " deck, pick a new card for it after each win, and win the game by defeating the boss."
const LOSS_TITLE := "Defeated"
const LOSS_TEXT := "The monster won this time."
const MENU_TEXT := "Main Menu"
const RETRY_TEXT := "Try Again"

## Set in the scene.
@export var hand : Hand
@export var deck : Deck
@export var player_play_area : PlayArea
@export var monster_play_area : PlayArea
@export var discard_pile : DiscardPile
@export var shift_token : ShiftToken
@export var end_turn_button : Control
@export var game_over_dialog : GameOverDialog
@export var run_counter : Control

var _popup : TutorialPopup
var _steps : Array[TutorialStep] = []
# The index in _steps of the next step waiting for its trigger, steps shown
# at any time aside.
var _next := 0
# Triggered steps waiting to show, oldest first, and whether one shows now
# (or waits for its delay).
var _queue : Array[TutorialStep] = []
var _showing := false
# The actions the last step closed allows (TutorialStep.allowed), or every
# one if `_allows_all`, unlocked once no step waits to show.
var _allowed : Array[PlayerActions.Action] = []
var _allows_all := false
# The steps shown at any time that have shown.
var _shown_any_time : Array[TutorialStep] = []
# True while the tutorial paused the tree, so it only unpauses its own pause.
var _paused := false
var _game_over := false

# --- Lifecycle ---

## Starts the tutorial's run (TutorialScript.new_run(), unsaved) and opens
## its scene. Marks the tutorial seen (Settings.tutorial_seen), so the main
## menu doesn't suggest it again.
static func open(tree: SceneTree) -> void:
	Settings.tutorial_seen = true
	Settings.save()
	RunManager.start_tutorial(TutorialScript.new_run())
	tree.change_scene_to_file(SCENE_PATH)

func _ready() -> void:
	hand.hand_size = HAND_SIZE
	deck.shuffles = false
	run_counter.hide()
	# The tutorial ends the game with its own window. Freed at once, before
	# the game starts, so it never shows: nothing else refers to it.
	game_over_dialog.free()
	game_over_dialog = null
	_steps = TutorialScript.steps()
	_popup = TutorialPopup.new()
	_popup.name = "Popup"
	add_child(_popup)
	PlayerActions.allow_only([])
	EventBus.game_started.connect(_on_game_started)
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.shifted.connect(_on_shifted)
	EventBus.card_played.connect(_on_player_event.bind(TutorialStep.Trigger.CARD_PLAYED))
	EventBus.card_discarded.connect(_on_player_event.bind(TutorialStep.Trigger.DISCARDED))
	EventBus.hold_changed.connect(_on_player_event.bind(TutorialStep.Trigger.HELD_BACK))
	EventBus.game_ended.connect(_on_game_ended)
	shift_token.pressed.connect(_on_event.bind(TutorialStep.Trigger.FORECAST_SHOWN, TutorialStep.ANY))

# Every action is allowed again for the games after the tutorial, and the
# tree never stays paused.
func _exit_tree() -> void:
	PlayerActions.allow_all()
	_unpause()

# --- Steps ---

## The steps, in order (TutorialScript.steps()). For tests.
func get_steps() -> Array[TutorialStep]:
	return _steps

## The window. For tests and the game driver.
func get_popup() -> TutorialPopup:
	return _popup

# The monster's face-down cards are in play once the game has started.
func _on_game_started() -> void:
	for card in monster_play_area.get_cards():
		if not card.revealed:
			card.turned_face_up.connect(_on_event.bind(TutorialStep.Trigger.REVEALED, TutorialStep.ANY))
	_on_event(TutorialStep.Trigger.GAME_STARTED, TutorialStep.ANY)

# The player's events only. A card discarded by the player is one dropped on
# the discard pile: the only other way a player card is discarded during
# their turn is a played instance resolving, and no step asks to discard
# while one can be played.
func _on_player_event(side: Side.Type, _card: CardData, trigger: TutorialStep.Trigger) -> void:
	if side == Side.Type.PLAYER:
		_on_event(trigger, side)

func _on_turn_started(side: Side.Type) -> void:
	_on_event(TutorialStep.Trigger.TURN_STARTED, side)

func _on_shifted(shift: Shift.Type) -> void:
	_on_event(TutorialStep.Trigger.SHIFTED, shift)

# Queues the steps `trigger` with `value` shows: the next step, and any step
# shown at any time that hasn't shown yet.
func _on_event(trigger: TutorialStep.Trigger, value: int) -> void:
	if _game_over:
		return
	for step in _steps:
		if step.any_time and not _shown_any_time.has(step) and step.matches(trigger, value):
			_shown_any_time.append(step)
			_enqueue(step)
	while _next < _steps.size() and _steps[_next].any_time:
		_next += 1
	if _next < _steps.size() and _steps[_next].matches(trigger, value):
		_enqueue_from_next()

# Queues the next step, and the steps that show right after it
# (TutorialStep.Trigger.NEXT) with it: the events after it may already come
# while it shows, such as the first turn's draw right after the game starts.
func _enqueue_from_next() -> void:
	_enqueue(_steps[_next])
	_next += 1
	while _next < _steps.size() and _steps[_next].trigger == TutorialStep.Trigger.NEXT:
		_enqueue(_steps[_next])
		_next += 1

# Locks every action until the step has shown, and shows it once the steps
# before it have.
func _enqueue(step: TutorialStep) -> void:
	PlayerActions.allow_only([])
	_queue.append(step)
	if not _showing:
		_show_next()

# Shows the steps waiting, oldest first, each after its delay with the tree
# paused, including those queued while it shows. Once none waits, unlocks
# the actions the steps closed allow.
func _show_next() -> void:
	_showing = true
	while not _queue.is_empty():
		var step : TutorialStep = _queue.pop_front()
		await Animations.wait(self, step.delay if step.delay >= 0.0 else TRIGGER_DELAY[step.trigger])
		if _game_over:
			return
		if step.hand_size > 0:
			hand.hand_size = step.hand_size
		await _show_window(step.title, step.text, [OK_TEXT], _target_rect(step.target), step.place)
		if _game_over:
			return
		if not step.keeps_allowed:
			_allowed = step.allowed
			_allows_all = step.allows_all
	_showing = false
	if _allows_all:
		PlayerActions.allow_all()
	else:
		PlayerActions.allow_only(_allowed)

# Shows the window with the tree paused, and returns the index of the button
# pressed once it is closed.
func _show_window(title: String, text: String, buttons: Array[String], target: Rect2,
		place: TutorialStep.Place) -> int:
	if not _paused:
		_paused = true
		get_tree().paused = true
	_popup.show_window(title, text, buttons, target, place)
	var button : int = await _popup.closed
	_unpause()
	return button

func _unpause() -> void:
	if _paused and is_inside_tree():
		get_tree().paused = false
	_paused = false

# --- Targets ---

# The rect `target` covers on the board, or one with no size for none.
func _target_rect(target: TutorialStep.Target) -> Rect2:
	match target:
		TutorialStep.Target.HAND:
			var cards := hand.get_cards()
			if cards.is_empty():
				return _panel_rect(hand)
			var rect := cards[0].get_global_rect()
			for card in cards:
				rect = rect.merge(card.get_global_rect())
			return rect
		TutorialStep.Target.PLAYER_ROW:
			return _panel_rect(player_play_area)
		TutorialStep.Target.MONSTER_ROW:
			return _panel_rect(monster_play_area)
		TutorialStep.Target.MONSTER_CARD:
			var creatures := monster_play_area.get_creatures()
			return creatures[0].get_global_rect() if not creatures.is_empty() else Rect2()
		TutorialStep.Target.SHIFT_TOKEN:
			return (shift_token.get_node(^"ClickArea") as Control).get_global_rect()
		TutorialStep.Target.END_TURN:
			return end_turn_button.get_global_rect()
		TutorialStep.Target.DISCARD_PILE:
			return _panel_rect(discard_pile)
	return Rect2()

# Every zone and pile has a Panel child that shows its area.
static func _panel_rect(zone: Node) -> Rect2:
	return (zone.get_node(^"Panel") as Control).get_global_rect()

# --- Game end ---

# Drops the steps still to come, and shows the result once the last hits
# have played: back to the main menu, or after a loss, the tutorial again.
func _on_game_ended(result: GameResult.Type) -> void:
	_game_over = true
	_queue.clear()
	PlayerActions.allow_only([])
	await Animations.wait(self, END_DELAY)
	var won := GameResult.winner(result) == Side.Type.PLAYER
	var buttons : Array[String] = [MENU_TEXT]
	if not won:
		buttons.push_front(RETRY_TEXT)
	var button := await _show_window(WIN_TITLE if won else LOSS_TITLE, WIN_TEXT if won else LOSS_TEXT,
			buttons, Rect2(), TutorialStep.Place.MIDDLE)
	if buttons[button] == RETRY_TEXT:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(MainMenu.SCENE_PATH)
