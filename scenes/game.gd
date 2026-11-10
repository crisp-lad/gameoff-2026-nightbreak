extends Node2D

func _ready() -> void:
	EventBus.game_started.emit()
