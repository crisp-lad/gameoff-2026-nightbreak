## Cards that have left play or the hand for good: INSTANCE cards once they
## resolve, cards that are killed, and cards discarded from the hand (by an
## ability, or by the player dropping one on the pile, Hand.drop_card()).
## Like a Deck, it holds card definitions, not Card nodes; a discarded Card
## node only flies onto the pile before it is freed.
##
## While the player drags a card over it (has_point()), it shows whether
## the card would be discarded there (drop_hint): a ring around the stack
## and a line above it, in DROP_COLORS.
class_name DiscardPile extends CardPile

## What the pile shows while a card is dragged over it (drop_hint).
## - NONE: nothing; no card is over it.
## - ALLOWED: the card would be discarded if dropped.
## - REFUSED: the card would fly back, as this turn's discard is used up.
enum DropHint { NONE, ALLOWED, REFUSED }

## Seconds a discarded card takes to fly onto the pile.
@export var discard_duration : float = 0.5
## Least seconds between two discarded cards starting to fly onto the pile,
## so several discarded at once (a mill, a random discard of more than one)
## are seen going on one by one (discard()).
@export var discard_gap : float = 0.25

## How far outside the stack a dropped card still counts as over it
## (has_point()), so the small pile on a phone is easy to hit: less on the
## left, where the deck sits close by.
const DROP_MARGIN := 40.0
const DROP_MARGIN_LEFT := 12.0
## The ring and line for each DropHint but NONE, and the ring's width and
## gap from the stack.
const DROP_COLORS : Dictionary[DropHint, Color] = {
	DropHint.ALLOWED: Color(1.0, 1.0, 1.0, 0.9),
	DropHint.REFUSED: Color(0.9, 0.2, 0.2, 0.9),
}
const DROP_TEXTS : Dictionary[DropHint, String] = {
	DropHint.ALLOWED: "Discard",
	DropHint.REFUSED: "Once per turn",
}
const DROP_RING_WIDTH := 6.0
const DROP_RING_GAP := 6.0
## The line's font size (larger on a phone, MobileUi) and its gap above the
## stack.
const DROP_FONT_SIZE := 28
const MOBILE_DROP_FONT_SIZE := 36
const DROP_LABEL_GAP := 8.0

## What the pile shows while a card is dragged over it. The hand sets it
## every frame of a drag (Hand._process()) and back to NONE when it ends.
var drop_hint := DropHint.NONE:
	set(value):
		if drop_hint == value:
			return
		drop_hint = value
		_update_drop_hint()

# The line above the stack, shown with the ring.
var _drop_label : OutlinedLabel
# When the next discarded card may start flying onto the pile, in
# Time.get_ticks_msec(): discard_gap after the last one started.
var _next_flight_msec := 0

# --- Lifecycle ---

func _ready() -> void:
	_drop_label = OutlinedLabel.new(MOBILE_DROP_FONT_SIZE if MobileUi.enabled else DROP_FONT_SIZE)
	_drop_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drop_label.visible = false
	# On the pile, not its Panel, which fades while the pile is empty.
	add_child(_drop_label)

# --- Lookup ---

## Returns the discard pile for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> DiscardPile:
	return SideNode.find(DiscardPile, p_side) as DiscardPile

# --- Discarding ---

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
##
## Only the flight waits: the card is in the pile at once. A card discarded
## less than discard_gap after the last one started flying waits at `from`
## for its turn, so cards discarded together go on one by one. Waiting cards
## sit under the ones queued before them, so of several milled from the same
## spot on the deck, the next to fly is the one on top. The wait is part of
## the card's tween, which dies with the card if the scene is freed first.
func discard(card: Card, from: Vector2) -> void:
	add_card(card.data)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card.global_position = from
	if card.is_landing():
		await card.landed
	var now := Time.get_ticks_msec()
	var delay := maxi(_next_flight_msec - now, 0)
	_next_flight_msec = now + delay + roundi(Animations.duration(discard_gap) * 1000.0)
	var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if delay > 0:
		move_child(card, 0)
		tween.tween_interval(delay / 1000.0)
		tween.tween_callback(func() -> void: card.z_index = Card.MOVING_Z_INDEX)
	else:
		card.z_index = Card.MOVING_Z_INDEX
	tween.tween_property(card, "position", _panel.position, Animations.duration(discard_duration))
	tween.tween_callback(card.queue_free)

# --- Drop target ---

## True if a card dropped with the mouse at `global_point` lands on the pile:
## over the stack or within DROP_MARGIN of it.
func has_point(global_point: Vector2) -> bool:
	var rect := _panel.get_global_rect().grow_individual(DROP_MARGIN_LEFT, DROP_MARGIN, DROP_MARGIN, DROP_MARGIN)
	return rect.has_point(global_point)

## The middle of the stack, in global coordinates: where the simulator drops
## a card to discard it, as a player would.
func get_global_center() -> Vector2:
	return _panel.get_global_rect().get_center()

func _update_drop_hint() -> void:
	var shown := drop_hint != DropHint.NONE
	_drop_label.visible = shown
	if shown:
		_drop_label.text = DROP_TEXTS[drop_hint]
		_drop_label.add_theme_color_override(&"font_color", DROP_COLORS[drop_hint])
		# Centred above the stack, however wide the line is.
		_drop_label.size = _drop_label.get_combined_minimum_size()
		_drop_label.position = Vector2(_panel.position.x + (_panel.size.x - _drop_label.size.x) / 2.0,
				_panel.position.y - DROP_RING_GAP - DROP_RING_WIDTH - DROP_LABEL_GAP - _drop_label.size.y)
	queue_redraw()

# Draws the card backs (CardPile), and the ring while drop_hint is set,
# outside the stack (it draws behind the Panel).
func _draw() -> void:
	super()
	if drop_hint == DropHint.NONE:
		return
	var ring := Rect2(_panel.position, _panel.size).grow(DROP_RING_GAP + DROP_RING_WIDTH / 2.0)
	draw_rect(ring, DROP_COLORS[drop_hint], false, DROP_RING_WIDTH)
