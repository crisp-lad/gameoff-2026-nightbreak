## Ends the player's turn when pressed. Enabled only while the player's turn
## can end (TurnManager.can_end_turn()): disabled outside it and while its
## combat resolves. On a phone (MobileUi) it is larger, so it can be tapped.
##
## A second line shows the bonus the next fatigue will give the monster
## (Combat.get_next_fatigue(), FATIGUE_TEXT). While ending the turn would
## bring that fatigue (TurnManager.will_fatigue(): no card played yet this
## turn), it warns instead, in WARNING_COLOR (FATIGUE_WARNING_TEXT). Without
## a combat there is no fatigue and only "End Turn" shows.
class_name EndTurnButton extends Button

const END_TURN_TEXT := "End Turn"
## Second line while a card has been played, or outside the player's turn.
const FATIGUE_TEXT := "Fatigue: +%d"
## Second line while ending the turn would bring fatigue.
const FATIGUE_WARNING_TEXT := "Monster gets +%d!"
## Text color of the button while it warns of fatigue.
const WARNING_COLOR := Color(1.0, 0.45, 0.35)
## The button's text colors that WARNING_COLOR replaces while it warns.
const WARNING_COLOR_NAMES : Array[StringName] = [&"font_color", &"font_hover_color",
		&"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]

## Set in the scene.
@export var turn_manager : TurnManager
## The button's position and size on a phone (MobileUi), where it must be
## big enough to tap. Set in the scene.
@export var mobile_rect : Rect2

# --- Lifecycle ---

func _ready() -> void:
	MobileUi.place(self, mobile_rect)
	# Disabled until the player's first turn starts.
	disabled = true
	_refresh_text()
	EventBus.turn_started.connect(_queue_refresh.unbind(1))
	# Once a turn ends it can't be ended again, so the button is disabled
	# before anyone can click it twice.
	EventBus.turn_ended.connect(_refresh.unbind(1))
	EventBus.card_played.connect(_refresh.unbind(2))
	pressed.connect(_on_pressed)

# --- Button ---

# Deferred, so it runs after every listener of the event: a player turn that
# starts with the deck out of cards ends the game right after turn_started.
func _queue_refresh() -> void:
	_refresh.call_deferred()

func _refresh() -> void:
	disabled = turn_manager == null or not turn_manager.can_end_turn(Side.Type.PLAYER)
	_refresh_text()

func _on_pressed() -> void:
	turn_manager.end_turn(Side.Type.PLAYER)

# --- Fatigue ---

# Shows the next fatigue's bonus under "End Turn", as a warning while ending
# the turn would bring it.
func _refresh_text() -> void:
	var combat := turn_manager.combat if turn_manager != null else null
	if combat == null:
		text = END_TURN_TEXT
		return
	var warn := not disabled and turn_manager.will_fatigue(Side.Type.PLAYER)
	var line := FATIGUE_WARNING_TEXT if warn else FATIGUE_TEXT
	text = END_TURN_TEXT + "\n" + line % combat.get_next_fatigue()
	for color_name in WARNING_COLOR_NAMES:
		if warn:
			add_theme_color_override(color_name, WARNING_COLOR)
		else:
			remove_theme_color_override(color_name)
