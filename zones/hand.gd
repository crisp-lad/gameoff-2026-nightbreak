## Cards in the hand are its child Card nodes. On its side's turn_started it
## draws from `deck` up to get_hand_size() (draw_card()). The hand size caps
## every draw except a draw ability's, which can exceed it. During
## its own turn a card can be dragged out and dropped on `play_area`
## (PlayArea.can_play() / play_card()), a creature anywhere in the row,
## or dropped on `discard_pile` to discard it, once per turn
## (can_discard()), so a dead card makes room for a draw next turn; dropped
## anywhere else, or on the pile once the turn's discard is used, it flies
## back.
## The tutorial can lock playing or discarding (PlayerActions): a locked
## drop flies back.
## Outside its turn cards can be hovered but not picked up. Right-clicking a
## card, or long-pressing it without dragging it away, shows it large
## (CardZone); a card picked up by that press goes back to its place first.
## Only the player has a hand (get_player_hand()).
class_name Hand extends CardZone

## Emitted when a modifier changes the hand size. `size` is the new value of
## get_hand_size().
signal hand_size_changed(size: int)
## Emitted when a card is picked up (`dragging` true) and when it is dropped
## or put back.
signal dragging_changed(dragging: bool)

## Number of cards the hand holds before modifiers. Use get_hand_size() for
## the current value.
@export var hand_size : int = 4
## The deck this hand draws from. Set in the scene. It shows the hand's
## count above its stack (_update_count()).
@export var deck : Deck:
	set(value):
		deck = value
		if is_node_ready():
			_update_count()
## Where cards dragged out of this hand are played. Set in the scene.
@export var play_area : PlayArea
## Where a card dragged out of this hand is dropped to discard it
## (can_discard()). Set in the scene; without one the player can't discard.
@export var discard_pile : DiscardPile

@export_group("Fan layout")
## Horizontal distance between card centres while the hand has room. Cards
## overlap more once the hand is wider than its Panel.
@export var card_spacing : float = 140.0
## Rotation between neighbouring cards, in degrees.
@export var fan_angle : float = 4.0
## How far the outermost card sits below the middle one.
@export var arc_height : float = 35.0
## Seconds a card takes to move to its new place.
@export var move_duration : float = 0.15
## Seconds a card dropped outside the play area takes to fly back to its
## place in the hand.
@export var return_duration : float = .75
## Seconds a drawn card takes to fly from the deck to its place in the hand.
@export var draw_duration : float = 0.5
## Least seconds between two drawn cards starting to fly from the deck, so
## several drawn at once (the turn's refill, a draw ability) are seen coming
## in one by one (draw_card()).
@export var draw_gap : float = 0.15
## How much the card under the mouse is enlarged so it can be read.
@export var hover_scale : float = 1.5

# Changes to the hand size from abilities. Each one is a unique object, so
# removing one (even twice) never removes a change from another source.
var _size_modifiers : Array[StatModifier] = []

# The card under the mouse, shown straight, enlarged and on top. Null if none.
var _hovered_card : Card = null
# The card following the mouse, or null if none. It is left out of the layout
# until it is dropped.
var _dragged_card : Card = null
# Cards flying into their place in the hand from elsewhere (drawn from the
# deck, or dropped outside the play area), with the seconds the move takes.
# They stay above the other cards until they land.
var _flying_cards : Dictionary[Card, float] = {}
# Spaces out the drawn cards' flights from the deck by draw_gap.
var _draws := FlightQueue.new()
# Drawn cards that haven't started flying yet, with when they may start
# (FlightQueue.book()). They stay hidden on the deck until then.
var _draw_starts : Dictionary[Card, int] = {}
# True during this side's turn, until it ends. Cards can only be picked up
# (and so played) then, not while the turn's combat resolves.
var _is_turn := false
# True once the player has discarded a card this turn (can_discard()).
var _has_discarded := false

# --- Lifecycle ---

func _ready() -> void:
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.turn_ended.connect(_on_turn_ended)
	set_process(false)
	# After the card has left or entered, unlike child_exiting_tree.
	child_order_changed.connect(_update_count)
	hand_size_changed.connect(_update_count.unbind(1))
	_update_count()

# Only runs while a card is dragged. Keeps the card centred on the mouse and
# shows what dropping it there would do (_show_drop_hints()).
func _process(_delta: float) -> void:
	_show_drop_hints(_follow_mouse())

# --- Lookup ---

## Returns the player's hand, or null if there is none. Only the player has a
## hand; the monster never does.
static func get_player_hand() -> Hand:
	return SideNode.find(Hand, Side.Type.PLAYER) as Hand

# --- Turns ---

func _on_turn_started(p_side: Side.Type) -> void:
	_is_turn = p_side == side
	if _is_turn:
		_has_discarded = false
		draw_to_hand_size()

func _on_turn_ended(p_side: Side.Type) -> void:
	if p_side == side:
		_is_turn = false

# --- Drawing ---

## Draws from `deck` until the hand is full or the deck is empty. Never
## discards if the hand already holds more.
func draw_to_hand_size() -> void:
	while draw_card():
		pass

## Draws one card from `deck` into the hand. Returns false without drawing if
## there is no deck or it is empty, and if the hand is full, unless
## `ignore_hand_size` is true (only a draw ability passes it: drawing from an
## ability may exceed the hand size). Every card entering a hand must go
## through here (or check is_full()) so the cap holds everywhere else.
##
## The card is in the hand at once, and its place in the fan is kept for it,
## but a card drawn less than draw_gap after the last one started flying
## waits hidden on the deck for its turn (_draw_wait()), so cards drawn
## together come in one by one, each with the draw sound as it sets off
## (_start_draw_flight()).
func draw_card(ignore_hand_size: bool = false) -> bool:
	if deck == null or (is_full() and not ignore_hand_size):
		return false
	var data := deck.draw_card()
	if data == null:
		return false
	var card := Card.create(data)
	add_child(card)
	card.global_position = deck.get_global_card_position()
	_flying_cards[card] = draw_duration
	_draw_starts[card] = _draws.book(draw_gap)
	if _draw_wait(card) > 0.0:
		card.hide()
	return true

# Seconds `card` still waits on the deck before flying into the hand
# (draw_card()), or 0 if it isn't waiting. Once the wait is over it starts
# the card's flight, in case the tween that would have was killed.
func _draw_wait(card: Card) -> float:
	if not _draw_starts.has(card):
		return 0.0
	var wait := FlightQueue.seconds_until(_draw_starts[card])
	if wait <= 0.0:
		_start_draw_flight(card)
	return wait

# A drawn card's wait on the deck is over: shows it and plays the draw sound.
# Only the first call for a card does anything, so the sound plays once per
# card even when both its tween and a new layout end the wait. Not a sound on
# EventBus.card_drawn: the cards of one draw are drawn in the same frame, and
# their sounds would blend into one.
func _start_draw_flight(card: Card) -> void:
	if _draw_starts.erase(card):
		card.show()
		Audio.play_sfx(Audio.Sfx.CARD_DRAW)

# The tween's wait for `card` on the deck is over (_move_card()). A tween is
# stepped by the whole frame's delta even in the frame it was made in, so
# after a long frame (the game scene loading before the first turn's draw)
# its wait ends before the card's start (FlightQueue time): then the move is
# stopped before it begins and the card laid out again for the time left, so
# the first turn's cards also come in draw_gap apart.
func _on_draw_wait_over(card: Card) -> void:
	if _draw_wait(card) > 0.0:
		_kill_tween(card)
		_queue_layout()

## True if the hand holds no card and `deck` has none left to draw (or there
## is no deck). Checked once the hand has drawn at the start of the player's
## turn: having no card at all then loses the game, unless the player still
## has a creature in play (TurnManager).
func is_out_of_cards() -> bool:
	return get_cards().is_empty() and (deck == null or deck.cards.is_empty())

# --- Discarding ---

## Discards `amount` random cards from the hand into its side's discard pile
## (_discard()). Stops early once the hand is empty.
func discard_random(amount: int) -> void:
	for i in amount:
		var cards := get_cards()
		if cards.is_empty():
			return
		_discard(cards.pick_random() as Card)

# Discards `card` from the hand (Card.discard()) with the discard sound, as
# it sets off for the pile (DiscardPile.discard()), so cards discarded
# together sound one by one. Not a sound on EventBus.card_discarded: that also
# announces cards leaving play (a kill, a spent instant), which have sounds
# of their own.
func _discard(card: Card) -> void:
	card.discard(true)

## True if the player can still discard a card this turn by dropping it on
## `discard_pile` (drop_card()): during this side's turn, before its one
## discard, unless discarding is locked (PlayerActions). Discarding frees a
## slot in the hand, which the next turn's refill draws into
## (draw_to_hand_size()).
func can_discard() -> bool:
	return _is_turn and not _has_discarded and discard_pile != null \
			and PlayerActions.allows(PlayerActions.Action.DISCARD)

# True if a card dropped with the mouse at `global_point` would land on
# `discard_pile`, whether or not it can still be discarded (can_discard()).
func _is_over_discard_pile(global_point: Vector2) -> bool:
	return discard_pile != null and discard_pile.has_point(global_point)

# Discards `card`, dropped on `discard_pile`, as this turn's discard: it is
# lowered as it flies onto the pile (Card.discard()), and logged.
func _discard_dropped(card: Card) -> void:
	_has_discarded = true
	EventBus.logged.emit("You discard %s from your hand" % CombatLog.name_of(card))
	card.put_down(discard_pile.discard_duration)
	_discard(card)

# --- Hand size ---

## True if the hand holds get_hand_size() cards or more. It can hold more
## when the hand size shrinks or a draw ability exceeds it; no cards are
## discarded then, and the next refill draws nothing.
func is_full() -> bool:
	return get_cards().size() >= get_hand_size()

## Returns the hand size including modifiers, never below 0. It is the most
## cards the hand is refilled to (only a draw ability goes past it).
func get_hand_size() -> int:
	var total := hand_size
	for modifier in _size_modifiers:
		total += modifier.amount
	return maxi(total, 0)

func add_size_modifier(modifier: StatModifier) -> void:
	_size_modifiers.append(modifier)
	hand_size_changed.emit(get_hand_size())

## Does nothing if `modifier` was already removed.
func remove_size_modifier(modifier: StatModifier) -> void:
	if _size_modifiers.has(modifier):
		_size_modifiers.erase(modifier)
		hand_size_changed.emit(get_hand_size())

# Shows how many cards the hand holds and its size on `deck`
# (Deck.show_hand_count()), which colors it while the hand holds more (after
# the size shrank, or after a draw ability exceeded it). Not while the hand
# is being freed, when the deck may already be gone.
func _update_count() -> void:
	if not is_instance_valid(deck) or is_queued_for_deletion() or deck.is_queued_for_deletion():
		return
	deck.show_hand_count(get_cards().size(), get_hand_size())

# --- Playing ---

## Ends a drag of `card` at `global_point`: discards the card if it is over
## `discard_pile` and the turn's discard isn't used yet (can_discard()),
## plays it if it can be played there (PlayArea.can_play(): over
## `play_area`, and over a creature for a card played on one) and playing
## isn't locked (PlayerActions), otherwise
## returns it to its place in the hand. Returns true if the card was
## discarded or played. The simulator and the game driver drop cards
## through here too.
func drop_card(card: Card, global_point: Vector2) -> bool:
	_stop_drag()
	if _is_over_discard_pile(global_point):
		if can_discard():
			_discard_dropped(card)
			return true
	elif _can_play_at(card, global_point):
		play_area.play_card(card, global_point)
		return true
	_return_card(card)
	return false

# True if `card` dropped at `global_point` would be played: over
# `play_area` where it can go (PlayArea.can_play()), while playing isn't
# locked (PlayerActions).
func _can_play_at(card: Card, global_point: Vector2) -> bool:
	return play_area != null and PlayerActions.allows(PlayerActions.Action.PLAY) \
			and play_area.can_play(card, global_point)

# Flies `card`, no longer dragged, back to its place in the hand.
func _return_card(card: Card) -> void:
	card.put_down(return_duration)
	_flying_cards[card] = return_duration
	_queue_layout()

# A long press that picked `card` up (_start_drag()) puts it back before it
# is shown.
func _on_card_long_pressed(card: Card) -> void:
	if card == _dragged_card:
		_stop_drag()
		_return_card(card)
	super(card)

# --- Card connections ---

func _on_child_entered(node: Node) -> void:
	super(node)
	var card := node as Card
	if card != null:
		card.hover_started.connect(_set_hovered.bind(card))
		card.hover_ended.connect(_clear_hovered.bind(card))
		card.pressed.connect(_start_drag.bind(card))
		card.released.connect(_on_card_released.bind(card))

# A card leaving the hand (played or discarded) stops reacting to hovers here
# and is reset, so it doesn't stay enlarged or tilted wherever it goes next.
# Move cards out with reparent(new_parent, false): the default keeps the global
# transform and would put the hand's scale and rotation back.
func _on_child_exiting(node: Node) -> void:
	super(node)
	var card := node as Card
	if card == null:
		return
	card.hover_started.disconnect(_set_hovered)
	card.hover_ended.disconnect(_clear_hovered)
	card.pressed.disconnect(_start_drag)
	card.released.disconnect(_on_card_released)
	_reset_card(card, 0)
	if card == _hovered_card:
		_hovered_card = null
	_flying_cards.erase(card)
	# A card leaving before its draw flight started is seen wherever it goes.
	_draw_starts.erase(card)
	card.show()
	if card == _dragged_card:
		_stop_drag()

# --- Hover ---

# Hovers are ignored while a card is dragged, so cards under the dragged one
# don't pop up.
func _set_hovered(card: Card) -> void:
	if _dragged_card != null:
		return
	if card != _hovered_card:
		Audio.play_hover_sfx(Audio.Sfx.HAND_CARD_HOVER)
	_hovered_card = card
	_queue_layout()

# Only clears if `card` is still the hovered one: the mouse may already have
# moved onto a neighbour, whose hover_started can arrive first.
func _clear_hovered(card: Card) -> void:
	if card == _hovered_card:
		_hovered_card = null
		_queue_layout()

# --- Dragging ---

# Picks the card up: it is shown straight, at normal size, lifted off the
# table (Card.pick_up()) and above everything else, and follows the mouse until
# released.
# Does nothing outside this side's turn.
func _start_drag(card: Card) -> void:
	if not _is_turn:
		return
	_kill_tween(card)
	_dragged_card = card
	_hovered_card = null
	_flying_cards.erase(card)
	_reset_card(card, Card.MOVING_Z_INDEX)
	# Before it is picked up, so the jump from its place to the mouse doesn't
	# count as the card being moved (Card.pick_up()).
	_follow_mouse()
	card.pick_up()
	set_process(true)
	_queue_layout()
	dragging_changed.emit(true)

# Centres the dragged card on the mouse, and returns the mouse position.
func _follow_mouse() -> Vector2:
	var point := get_global_mouse_position()
	_dragged_card.global_position = point - _dragged_card.size / 2.0
	return point

func _on_card_released(card: Card) -> void:
	if card == _dragged_card:
		drop_card(card, get_global_mouse_position())

# Also clears the highlights, before a dropped card's ability triggers.
func _stop_drag() -> void:
	_clear_highlights()
	var was_dragging := _dragged_card != null
	_dragged_card = null
	set_process(false)
	if was_dragging:
		dragging_changed.emit(false)

# --- Drag highlights ---

# Shows what dropping the dragged card with the mouse at `point` would do.
# Over the play area, it highlights the cards in play the card's abilities
# would change and, for a creature, opens a gap in the row where it would go.
# The discard pile says "Discard" from the moment a card is picked up while
# it can be discarded, so the player sees they may drop it there, and rings
# its stack while the card is over it (DiscardPile.drop_hint, card_over). Over
# the pile it also says when the discard can't be taken; elsewhere that would
# be noise, so it says nothing.
func _show_drop_hints(point: Vector2) -> void:
	var over_pile := _is_over_discard_pile(point)
	if discard_pile != null:
		if can_discard():
			discard_pile.drop_hint = DiscardPile.DropHint.ALLOWED
		else:
			discard_pile.drop_hint = DiscardPile.DropHint.REFUSED if over_pile else DiscardPile.DropHint.NONE
		discard_pile.card_over = over_pile
	if play_area != null and play_area.has_point(point) and not over_pile \
			and PlayerActions.allows(PlayerActions.Action.PLAY):
		play_area.highlight_targets_of(_dragged_card, point)
		play_area.show_drop_gap(_dragged_card, point)
	else:
		_clear_play_highlights()

# Clears every highlight of the drag: the discard pile's (_show_drop_hints()) and
# the play area's (_clear_play_highlights()).
func _clear_highlights() -> void:
	if discard_pile != null:
		discard_pile.drop_hint = DiscardPile.DropHint.NONE
		discard_pile.card_over = false
	_clear_play_highlights()

# Clears the highlights of the cards in play and of the dragged card, which is
# highlighted when its ability affects it.
func _clear_play_highlights() -> void:
	if _dragged_card != null:
		_dragged_card.clear_highlight()
	if play_area != null:
		play_area.clear_highlights()

# --- Layout ---

# Fans the cards out along an arc centred in the Panel, the middle card highest
# and outer cards tilted away from it. Child order is left-to-right order.
func _layout_cards() -> void:
	var cards := get_cards()
	cards.erase(_dragged_card)
	if cards.is_empty():
		return
	var area := _panel.size
	var card_size := cards[0].size
	var spacing := _fit_spacing(card_spacing, card_size.x, cards.size())
	var middle := (cards.size() - 1) / 2.0
	for i in cards.size():
		var offset := i - middle
		# -1 for the leftmost card, 1 for the rightmost.
		var spread := offset / middle if middle > 0.0 else 0.0
		var angle := deg_to_rad(offset * fan_angle)
		# Where the card's centre goes.
		var centre := Vector2(area.x / 2.0 + offset * spacing,
				area.y / 2.0 + spread * spread * arc_height)
		var card := cards[i]
		var card_scale := 1.0
		var duration := move_duration
		card.z_index = 0
		if card == _hovered_card:
			# Grow upwards from the bottom of the hand. The enlarged card
			# still covers the spot it was in, so the mouse stays on it
			# instead of flickering between hovered and not.
			angle = 0.0
			card_scale = hover_scale
			centre.y = area.y - card_size.y * card_scale / 2.0
			card.z_index = 1
		if _flying_cards.has(card):
			duration = _flying_cards[card]
			card.z_index = Card.MOVING_Z_INDEX
		# Rotate and scale around the card's centre, not its top-left corner.
		card.pivot_offset = card_size / 2.0
		var tween := _move_card(card, centre - card_size / 2.0, angle, card_scale, duration,
				_draw_wait(card))
		if _flying_cards.has(card):
			tween.finished.connect(_on_flight_finished.bind(card))

# Moves `card` to its place over `duration` seconds. A drawn card still
# waiting for its turn (`delay` > 0, _draw_wait()) stays hidden on the deck
# until it starts.
func _move_card(card: Card, target: Vector2, angle: float, card_scale: float,
		duration: float, delay: float) -> Tween:
	var tween := _start_tween(card)
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(_on_draw_wait_over.bind(card))
	# The moves below start together, with the card being shown.
	tween.set_parallel()
	duration = Animations.duration(duration)
	tween.tween_property(card, "position", target, duration)
	tween.tween_property(card, "rotation", angle, duration)
	tween.tween_property(card, "scale", Vector2.ONE * card_scale, duration)
	return tween

# Shows the card straight and at normal size, drawn at `z`.
func _reset_card(card: Card, z: int) -> void:
	card.rotation = 0.0
	card.scale = Vector2.ONE
	card.z_index = z

# A flying card has landed: lay out again so it drops back to its normal draw
# order.
func _on_flight_finished(card: Card) -> void:
	if _flying_cards.erase(card):
		_queue_layout()
