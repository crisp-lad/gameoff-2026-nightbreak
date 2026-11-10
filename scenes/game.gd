extends Node2D

func _ready() -> void:
	EventBus.game_started.emit()
	EventBus.turn_started.emit(Side.Type.PLAYER)
