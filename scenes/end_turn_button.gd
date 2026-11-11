## Ends the player's turn when pressed. Disabled outside the player's turn.
class_name EndTurnButton extends Button

## Set in the scene.
@export var turn_manager : TurnManager

func _ready() -> void:
	# Disabled until the player's first turn starts.
	disabled = true
	EventBus.turn_started.connect(_on_turn_started)
	pressed.connect(_on_pressed)

func _on_turn_started(side: Side.Type) -> void:
	disabled = side != Side.Type.PLAYER

func _on_pressed() -> void:
	turn_manager.end_turn(Side.Type.PLAYER)
