## Holds one Card shown at a larger scale inside a Container (CardViewer,
## GameOverDialog, CardGrid). A Container sizes each child to its minimum size and
## resets its scale, so the card can't be scaled directly: the frame takes the
## scaled size instead and the card is scaled inside it. The frame ignores the
## mouse, so clicks still reach the card and a ScrollContainer can still be
## dragged by touch.
class_name CardFrame extends Control

## Returns a new frame holding `card`, which isn't in the tree yet, at
## `card_scale`.
static func create(card: Card, card_scale: float) -> CardFrame:
	var frame := CardFrame.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = card.size * card_scale
	card.scale = Vector2.ONE * card_scale
	frame.add_child(card)
	return frame

## Returns the card held by the frame among `container`'s children at
## `point`, in `container`'s own coordinates, or null if none.
static func get_card_at(container: Node, point: Vector2) -> Card:
	for child in container.get_children():
		var frame := child as Control
		if frame != null and frame.get_rect().has_point(point):
			var cards := Card.get_child_cards(frame)
			return cards[0] if not cards.is_empty() else null
	return null

## Returns the cards held by the frames among `container`'s children, in
## child order.
static func get_cards(container: Node) -> Array[Card]:
	var cards : Array[Card] = []
	for child in container.get_children():
		cards.append_array(Card.get_child_cards(child))
	return cards
