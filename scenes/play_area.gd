## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card.
class_name PlayArea extends CardZone

## Horizontal gap between neighbouring cards while the row fits in the Panel.
## Cards overlap once the row is wider than the Panel.
@export var card_gap : float = 20.0

func _ready() -> void:
	EventBus.turn_started.connect(_on_turn_started.unbind(1))

## Returns the play area for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> PlayArea:
	return SideNode.find(PlayArea, p_side) as PlayArea

## Returns the face-up CREATURE cards in play here, left to right: the cards
## that attack and are attacked in combat.
func get_creatures() -> Array[Card]:
	var creatures : Array[Card] = []
	for card in get_cards():
		if card.revealed and card.data != null and card.data.has_stats():
			creatures.append(card)
	return creatures

## True if any card here is face down (not yet revealed).
func has_face_down_card() -> bool:
	return get_cards().any(func(card: Card) -> bool: return not card.revealed)

## Reveals the leftmost face-down card, which triggers its ability for the
## current shift (Card.revealed). Returns false if every card is face up.
func reveal_next() -> bool:
	for card in get_cards():
		if not card.revealed:
			card.revealed = true
			return true
	return false

## The middle of the area cards are laid out in, in global coordinates.
func get_global_center() -> Vector2:
	return _panel.get_global_rect().get_center()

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
	# would come along. The card stays where it was dropped until the layout
	# places it, so an INSTANCE that resolves right away is discarded from
	# there.
	var dropped_at := card.global_position
	card.reparent(self, false)
	card.global_position = dropped_at
	if index < cards.size():
		move_child(card, cards[index].get_index())
	_on_played(card)

## Creates a card from `data` (e.g. just drawn from a deck) and plays it at the
## right end of the row, like play_card(). A card played face down
## (`revealed` false) doesn't trigger until it is revealed (Card.revealed).
func play_new_card(data: CardData, revealed: bool) -> void:
	var card := _new_card(data)
	card.revealed = revealed
	add_child(card)
	_on_played(card)

# Emits EventBus.card_played for `card`, which was just put in play, then
# triggers its ability for the current shift.
func _on_played(card: Card) -> void:
	EventBus.card_played.emit(side, card.data)
	# Last, because an INSTANCE is freed once it resolves.
	card.apply_current_shift()

## Returns the cards that `card`'s ability for `shift` would affect if `card`
## were played at `global_point`: cards in play, and `card` itself if it is
## affected (see Ability.get_targets()). Empty if the card has no ability in
## that shift.
func get_cards_affected_by(card: Card, global_point: Vector2, shift: Shift.Type) -> Array[Card]:
	var ability := card.get_ability(shift)
	if ability == null:
		return []
	var row := get_cards()
	row.insert(_drop_index(row, global_point), card)
	return ability.get_targets(card, row)

## Highlights the cards that `card`'s day and night abilities would affect if
## it were played at `global_point`, `card` itself included
## (Card.highlight_shifts), and marks those its ability for the current shift
## affects, which happens as soon as it is dropped (Card.highlight_now). Used
## while `card` is dragged over this play area.
func highlight_targets_of(card: Card, global_point: Vector2) -> void:
	var token := ShiftToken.get_shift_token()
	var targets_by_shift : Dictionary[Shift.Type, Array] = {}
	for shift : Shift.Type in Shift.Type.values():
		targets_by_shift[shift] = get_cards_affected_by(card, global_point, shift)
	var cards := get_cards()
	cards.append(card)
	for highlighted in cards:
		var shifts : Array[Shift.Type] = []
		for shift : Shift.Type in Shift.Type.values():
			if targets_by_shift[shift].has(highlighted):
				shifts.append(shift)
		highlighted.highlight_shifts = shifts
		highlighted.highlight_now = token != null and shifts.has(token.shift_type)

## Clears the highlight of every card in play here.
func clear_highlights() -> void:
	for card in get_cards():
		card.clear_highlight()

# Every card that survived the last turn's combat is fully healed when the
# next turn starts.
func _on_turn_started() -> void:
	for card in get_cards():
		card.heal()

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
