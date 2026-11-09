extends Node2D

func _ready() -> void:
	print("Game ready")
	EventBus.game_started.emit()
