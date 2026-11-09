extends Node

signal game_started
signal game_ended

signal player_turn_ended
signal player_card_played
signal player_was_hit
signal player_killed
signal player_card_drawn

signal monster_was_hit
signal monster_phase_ended
signal monster_turn_ended
signal monster_killed
signal monster_card_drawn

signal shifted_day
signal shifted_night

func _ready() -> void:
	print("event bus ready")
