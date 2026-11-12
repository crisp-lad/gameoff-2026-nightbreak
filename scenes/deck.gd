## A Card node is only created for a card when it is drawn (Hand.draw_card()).
class_name Deck extends CardPile

func _ready() -> void:
	EventBus.game_started.connect(shuffle)

## Shuffles the deck into a random order.
func shuffle() -> void:
	cards.shuffle()

## Removes the top card and returns it, or returns null if the deck is empty.
func draw_card() -> CardData:
	if cards.is_empty():
		return null
	var card : CardData = cards.pop_back()
	_update_count()
	EventBus.card_drawn.emit(side, card)
	return card
