## Cards that have left play for good: INSTANCE cards once they resolve and
## cards that are killed. Like a Deck, it holds card definitions, not Card
## nodes; a discarded Card node only flies onto the pile before it is freed.
class_name DiscardPile extends CardPile

## Seconds a discarded card takes to fly onto the pile.
@export var discard_duration : float = 0.5

## Returns the discard pile for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> DiscardPile:
	return SideNode.find(DiscardPile, p_side) as DiscardPile

## Adds `card` to the top of the pile.
func add_card(card: CardData) -> void:
	cards.append(card)
	_update_count()
	EventBus.card_discarded.emit(side, card)

## Adds `card`'s definition to the pile (add_card()), then flies the node from
## `from` (its top-left corner, in global coordinates) onto the pile and frees
## it. `card` must already be out of the tree: it has left its zone. A card
## still flying to where it was played (an INSTANCE that resolved at once,
## Card.is_landing()) lands there first.
func discard(card: Card, from: Vector2) -> void:
	add_card(card.data)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card.global_position = from
	if card.is_landing():
		await card.landed
	card.z_index = Card.MOVING_Z_INDEX
	var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(card, "position", _panel.position, Animations.duration(discard_duration))
	tween.tween_callback(card.queue_free)
