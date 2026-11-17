## Ends the player's turn when pressed. Enabled only while the player's turn
## can end (TurnManager.can_end_turn()): disabled outside it and while its
## combat resolves. On a phone (MobileUi) it is larger, so it can be tapped.
class_name EndTurnButton extends Button

## Set in the scene.
@export var turn_manager : TurnManager
## The button's position and size on a phone (MobileUi), where it must be
## big enough to tap. Set in the scene.
@export var mobile_rect : Rect2

# --- Lifecycle ---

func _ready() -> void:
	if MobileUi.enabled:
		position = mobile_rect.position
		size = mobile_rect.size
	# Disabled until the player's first turn starts.
	disabled = true
	EventBus.turn_started.connect(_queue_refresh.unbind(1))
	# Once a turn ends it can't be ended again, so the button is disabled
	# before anyone can click it twice.
	EventBus.turn_ended.connect(_refresh.unbind(1))
	pressed.connect(_on_pressed)

# --- Button ---

# Deferred, so it runs after every listener of the event: a player turn that
# starts with the deck out of cards ends the game right after turn_started.
func _queue_refresh() -> void:
	_refresh.call_deferred()

func _refresh() -> void:
	disabled = turn_manager == null or not turn_manager.can_end_turn(Side.Type.PLAYER)

func _on_pressed() -> void:
	turn_manager.end_turn(Side.Type.PLAYER)
