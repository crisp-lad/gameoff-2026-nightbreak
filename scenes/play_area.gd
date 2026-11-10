class_name PlayArea extends Node2D

@export var side : Side.Type

## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card.
func get_cards() -> Array[Card]:
	var result : Array[Card] = []
	for child in get_children():
		var card := child as Card
		if card != null:
			result.append(card)
	return result

## Returns the card `offset` slots away from `card` (negative is left,
## positive is right), or null if there is no card there or `card` is not in
## this play area.
func get_card_beside(card: Card, offset: int) -> Card:
	var cards := get_cards()
	var index := cards.find(card)
	if index == -1:
		return null
	var target := index + offset
	if target < 0 or target >= cards.size():
		return null
	return cards[target]
