extends Node2D

## Set in the scene.
@export var turn_manager : TurnManager

func _ready() -> void:
	EventBus.game_started.emit()
	turn_manager.start(Side.Type.PLAYER)
