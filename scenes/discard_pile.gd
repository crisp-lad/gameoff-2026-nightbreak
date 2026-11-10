## Cards that have left play for good: INSTANCE cards once they resolve and
## cards that are killed. Like a Deck, it holds card definitions, not Card
## nodes.
class_name DiscardPile extends SideNode

## Card definitions in this pile, in the order they were discarded (the most
## recent is last).
@export var cards: Array[CardData]

## Returns the discard pile for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> DiscardPile:
	return SideNode.find(DiscardPile, p_side) as DiscardPile

## Adds `card` to the top of the pile.
func add_card(card: CardData) -> void:
	cards.append(card)
	EventBus.card_discarded.emit(side, card)
