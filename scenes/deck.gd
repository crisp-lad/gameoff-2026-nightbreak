extends Node2D

enum DeckType {PLAYER, MONSTER}

@export var deck_type : DeckType
@export var cards: Array[CardType]

func draw_card() -> void:
	print("card drawn")
	if deck_type == DeckType.PLAYER:
		EventBus.player_card_drawn.emit()
	if deck_type == DeckType.MONSTER:
		EventBus.monster_card_drawn.emit()
