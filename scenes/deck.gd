## A Card node is only created for a card when it is drawn (Hand.draw_card()).
class_name Deck extends CardPile

func _ready() -> void:
	EventBus.game_started.connect(shuffle)

## Shuffles the deck into a random order, then swaps a random CREATURE onto
## the top, so the first turn's draw always holds a creature to play. Does
## only the shuffle if the deck has no creature.
func shuffle() -> void:
	cards.shuffle()
	var creatures := range(cards.size()).filter(
			func(i: int) -> bool: return cards[i].has_stats())
	if creatures.is_empty():
		return
	var index : int = creatures.pick_random()
	var top := cards.size() - 1
	var creature := cards[index]
	cards[index] = cards[top]
	cards[top] = creature

## Removes the top card and returns it, or returns null if the deck is empty.
func draw_card() -> CardData:
	if cards.is_empty():
		return null
	var card : CardData = cards.pop_back()
	_update_count()
	EventBus.card_drawn.emit(side, card)
	return card
