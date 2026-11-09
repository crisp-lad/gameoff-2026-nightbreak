extends Node2D

enum DeckType {PLAYER, MONSTER}

@export var deck_type : DeckType
## Card definitions in this deck. A Card node is only created for a card when
## it is drawn.
@export var cards: Array[CardData]

func draw_card() -> void:
	print("card drawn")
	if deck_type == DeckType.PLAYER:
		EventBus.player_card_drawn.emit()
	if deck_type == DeckType.MONSTER:
		EventBus.monster_card_drawn.emit()
