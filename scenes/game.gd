extends Node2D

## Set in the scene.
@export var turn_manager : TurnManager

# Everything set up on game start (e.g. the deck shuffle, the monster's cards)
# is done before the first turn starts.
func _ready() -> void:
	EventBus.game_started.emit()
	turn_manager.start(Side.Type.PLAYER)
