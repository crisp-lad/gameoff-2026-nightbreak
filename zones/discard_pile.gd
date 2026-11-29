## Cards that have left play or the hand for good: INSTANCE cards once they
## resolve, cards that are killed, and cards discarded from the hand (by an
## ability, or by the player dropping one on the pile, Hand.drop_card()).
## Like a Deck, it holds card definitions, not Card nodes; a discarded Card
## node only flies onto the pile before it is freed.
##
## The top card is shown face up and greyed out like a used-up card on the
## stack (_show_top_card()), once it has landed: a card still flying onto
## the pile isn't shown there yet.
##
## While the player drags a card, it shows a line above the stack saying
## whether the card can be discarded there (drop_hint), and a ring around
## the stack while the card is over it (card_over, has_point()), both in
## DROP_COLORS.
class_name DiscardPile extends CardPile

## What the pile's line says while a card is dragged (drop_hint).
## - NONE: nothing; no card is dragged, or it can't be discarded.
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
## The line's gap above the stack.
const DROP_LABEL_GAP := 8.0

## What the pile's line says while a card is dragged. The hand sets it
## every frame of a drag (Hand._process()) and back to NONE when it ends.
var drop_hint := DropHint.NONE:
	set(value):
		if drop_hint == value:
			return
		drop_hint = value
		_update_drop_hint()
## True while the dragged card is over the pile: the ring shows around the
## stack, in drop_hint's colour. Set by the hand with drop_hint.
var card_over := false:
	set(value):
		if card_over == value:
			return
		card_over = value
		queue_redraw()

# The line above the stack, shown with the ring.
var _drop_label : OutlinedLabel
# Spaces out the discarded cards' flights onto the pile by discard_gap.
var _flights := FlightQueue.new()
# How many discarded cards are still flying onto the pile (discard()). They
# are the top ones in `cards`, in the order they land.
var _flights_in_air := 0
# The top landed card, shown face up on the stack, or null while there is
# none. Only for showing: it ignores the mouse, so clicks reach the stack.
var _top_card : Card = null

# --- Lifecycle ---

func _ready() -> void:
	_drop_label = OutlinedLabel.new(UiTheme.FontSize.BODY)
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
## `sound` plays the discard sound as the card sets off (_take_off()), so
## cards discarded together sound one by one too.
func discard(card: Card, from: Vector2, sound := false) -> void:
	# Before add_card(), so the stack doesn't show the card before it lands.
	_flights_in_air += 1
	add_card(card.data)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card.global_position = from
	if card.is_landing():
		await card.landed
	var start := _flights.book(discard_gap)
	if FlightQueue.seconds_until(start) > 0.0:
		move_child(card, 0)
	_fly(card, start, sound)

# Flies `card` onto the pile once its booked `start` (FlightQueue time) has
# come, waiting at its place until then.
func _fly(card: Card, start: int, sound: bool) -> void:
	var delay := FlightQueue.seconds_until(start)
	var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if delay > 0.0:
		tween.tween_interval(delay)
		# Weakly, so the tween doesn't keep itself alive through its callback.
		tween.tween_callback(_on_wait_over.bind(card, start, sound, weakref(tween)))
	else:
		_take_off(card, sound)
	tween.tween_property(card, "position", _panel.position, Animations.duration(discard_duration))
	tween.tween_callback(_on_flight_landed.bind(card))

# The tween's wait for `card` is over (_fly()). A tween is stepped by the
# whole frame's delta even in the frame it was made in, so after a long frame
# its wait ends before the card's `start`: then the flight is stopped before
# it begins and waits again for the time left, so cards discarded together
# still go on discard_gap apart.
func _on_wait_over(card: Card, start: int, sound: bool, tween: WeakRef) -> void:
	if FlightQueue.seconds_until(start) > 0.0:
		(tween.get_ref() as Tween).kill()
		_fly(card, start, sound)
	else:
		_take_off(card, sound)

# `card` sets off for the pile: it flies above the other cards, with the
# discard sound if `sound`.
func _take_off(card: Card, sound: bool) -> void:
	card.z_index = Card.MOVING_Z_INDEX
	if sound:
		Audio.play_sfx(Audio.Sfx.CARD_DISCARD)

# `card` has landed on the stack: it is freed, and the stack shows it face up
# in its place.
func _on_flight_landed(card: Card) -> void:
	card.queue_free()
	_flights_in_air -= 1
	_show_top_card()

# --- Top card ---

# Also shows the new top card, as the count changes whenever `cards` does.
func _update_count() -> void:
	super()
	_show_top_card()

# Shows the top card that has landed face up and greyed out on the stack,
# under the count (Card.create_for_display(), Card.greyed_out), or none while
# every card is still flying or the pile is empty. Keeps the shown card if it
# is still the top one. With no card shown the stack looks empty (faded),
# even while the first cards fly onto it, so their back doesn't flash on it.
func _show_top_card() -> void:
	if not is_node_ready():
		return
	var index := cards.size() - 1 - _flights_in_air
	var top : CardData = cards[index] if index >= 0 else null
	if _top_card == null or _top_card.data != top:
		_replace_top_card(top)
	_panel.modulate.a = EMPTY_ALPHA if _top_card == null else 1.0

# Frees the shown top card and shows `top` instead, or nothing if null.
func _replace_top_card(top: CardData) -> void:
	if _top_card != null:
		_top_card.queue_free()
		_top_card = null
	if top == null:
		return
	_top_card = Card.create_for_display(top)
	_top_card.greyed_out = true
	_top_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_top_card)
	# Over the card back, under the count.
	_panel.move_child(_top_card, 1)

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

# Draws the card backs (CardPile), and the ring while a card is over the pile
# with drop_hint set, outside the stack (it draws behind the Panel).
func _draw() -> void:
	super()
	if not card_over or drop_hint == DropHint.NONE:
		return
	var ring := Rect2(_panel.position, _panel.size).grow(DROP_RING_GAP + DROP_RING_WIDTH / 2.0)
	draw_rect(ring, DROP_COLORS[drop_hint], false, DROP_RING_WIDTH)
