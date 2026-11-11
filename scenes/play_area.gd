## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card.
class_name PlayArea extends CardZone

## Horizontal gap between neighbouring cards while the row fits in the Panel.
## Cards overlap once the row is wider than the Panel.
@export var card_gap : float = 20.0

var _layout_queued := false

@onready var _panel : Control = $Panel

func _ready() -> void:
	child_order_changed.connect(_queue_layout)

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

## True if `global_point` (e.g. the mouse position) is over this play area.
func has_point(global_point: Vector2) -> bool:
	return _panel.get_global_rect().has_point(global_point)

## Moves `card` into play, between the cards left and right of
## `global_point`'s x position, emits EventBus.card_played, then triggers the
## card's ability for the current shift. The drop position matters because
## abilities act on a card's neighbours. An INSTANCE resolves right away and is
## discarded.
func play_card(card: Card, global_point: Vector2) -> void:
	var next := _first_card_right_of(to_local(global_point).x)
	# Not keeping the global transform: the old parent's scale and rotation
	# would come along. The layout places the card.
	card.reparent(self, false)
	if next != null:
		move_child(card, next.get_index())
	EventBus.card_played.emit(side, card.data)
	# Last, because an INSTANCE is freed once it resolves.
	var token := ShiftToken.get_shift_token()
	if token != null:
		card.apply_shift(token.shift_type)

# Returns the leftmost card whose centre is right of `local_x`, or null.
func _first_card_right_of(local_x: float) -> Card:
	for card in get_cards():
		if card.position.x + card.size.x / 2.0 > local_x:
			return card
	return null

# Deferred so several changes in a row (a card played, one discarded) are laid
# out once, after a leaving card is gone.
func _queue_layout() -> void:
	if not _layout_queued:
		_layout_queued = true
		_layout_cards.call_deferred()

# Places the cards in one row centred in the Panel, in child order.
func _layout_cards() -> void:
	_layout_queued = false
	var cards := get_cards()
	if cards.is_empty():
		return
	var area := _panel.size
	var card_size := cards[0].size
	var spacing := card_size.x + card_gap
	if cards.size() > 1:
		spacing = minf(spacing, (area.x - card_size.x) / (cards.size() - 1))
	var row_width := card_size.x + spacing * (cards.size() - 1)
	var left := (area.x - row_width) / 2.0
	for i in cards.size():
		cards[i].position = Vector2(left + i * spacing, (area.y - card_size.y) / 2.0)
