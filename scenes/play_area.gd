## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card.
class_name PlayArea extends CardZone

## Horizontal gap between neighbouring cards while the row fits in the Panel.
## Cards overlap once the row is wider than the Panel.
@export var card_gap : float = 20.0

## True if `global_point` (e.g. the mouse position) is over this play area.
func has_point(global_point: Vector2) -> bool:
	return _panel.get_global_rect().has_point(global_point)

## Moves `card` into play, between the cards left and right of
## `global_point`'s x position, emits EventBus.card_played, then triggers the
## card's ability for the current shift. The drop position matters because
## abilities act on a card's neighbours. An INSTANCE resolves right away and is
## discarded.
func play_card(card: Card, global_point: Vector2) -> void:
	var cards := get_cards()
	var index := _drop_index(cards, global_point)
	# Not keeping the global transform: the old parent's scale and rotation
	# would come along. The layout places the card.
	card.reparent(self, false)
	if index < cards.size():
		move_child(card, cards[index].get_index())
	EventBus.card_played.emit(side, card.data)
	# Last, because an INSTANCE is freed once it resolves.
	var token := ShiftToken.get_shift_token()
	if token != null:
		card.apply_shift(token.shift_type)

## Returns the cards in play that `card`'s ability for the current shift
## would change if `card` were played at `global_point`, not counting `card`
## itself. Used to highlight them while `card` is dragged over this play area.
## Empty if there is no shift token or the card has no ability in that shift.
func get_cards_affected_by(card: Card, global_point: Vector2) -> Array[Card]:
	var token := ShiftToken.get_shift_token()
	var ability := card.get_ability(token.shift_type) if token != null else null
	if ability == null:
		return []
	var row := get_cards()
	row.insert(_drop_index(row, global_point), card)
	var targets := ability.get_targets(card, row)
	targets.erase(card)
	return targets

## Highlights the cards in `cards` and clears the highlight of every other card
## in play here. Pass an empty array to clear them all.
func highlight_cards(cards: Array[Card]) -> void:
	for card in get_cards():
		card.highlighted = cards.has(card)

# Returns where in `cards` (this play area's cards, left to right) a card
# dropped at `global_point` goes: the index of the leftmost card whose centre
# is right of the point, or cards.size() if there is none.
func _drop_index(cards: Array[Card], global_point: Vector2) -> int:
	var local_x := to_local(global_point).x
	for i in cards.size():
		if cards[i].position.x + cards[i].size.x / 2.0 > local_x:
			return i
	return cards.size()

# Places the cards in one row centred in the Panel, in child order.
func _layout_cards() -> void:
	var cards := get_cards()
	if cards.is_empty():
		return
	var area := _panel.size
	var card_size := cards[0].size
	var spacing := _fit_spacing(card_size.x + card_gap, card_size.x, cards.size())
	var row_width := card_size.x + spacing * (cards.size() - 1)
	var left := (area.x - row_width) / 2.0
	for i in cards.size():
		cards[i].position = Vector2(left + i * spacing, (area.y - card_size.y) / 2.0)
