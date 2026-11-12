## Ends the player's turn when pressed. Disabled outside the player's turn,
## including while its end of turn (combat) resolves.
class_name EndTurnButton extends Button

## Set in the scene.
@export var turn_manager : TurnManager

func _ready() -> void:
	# Disabled until the player's first turn starts.
	disabled = true
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.turn_ended.connect(_on_turn_ended)
	pressed.connect(_on_pressed)

func _on_turn_started(side: Side.Type) -> void:
	disabled = side != Side.Type.PLAYER

func _on_turn_ended(_side: Side.Type) -> void:
	disabled = true

func _on_pressed() -> void:
	turn_manager.end_turn(Side.Type.PLAYER)
