## Base class for side nodes that hold cards as child Card nodes (Hand,
## PlayArea). Right-clicking one of its face-up cards, or long-pressing it
## (CardPress: on a phone, holding a finger on it), shows it large in
## `viewer`, with the cards attached to it (CardViewer.show_card()): on a
## phone nothing can be hovered and cards are small, so this is how cards are
## read there. Doing so on a card attached to one of its cards shows that
## card alone: it has no cards attached itself. A click (or tap) on a card is
## the zone's own action (_on_card_clicked()), e.g. holding a creature back
## in PlayArea; a drag is neither.
class_name CardZone extends SideNode

## Shows a right-clicked or long-pressed card. A fixed pairing set in the
## game scene; without one, nothing is shown.
@export var viewer : CardViewer

var _layout_queued := false
# The running move of each card (_start_tween()), killed before starting a
# new one so two tweens never fight over the same card.
var _tweens : Dictionary[Card, Tween] = {}
# The last press on one of the zone's cards: a click, a long press or a drag.
var _press := CardPress.new(self)

# The area the cards are laid out in. Every zone scene has a Panel child.
@onready var _panel : Control = $Panel

# --- Lifecycle ---

# Connected in _init, not _ready, so a subclass's _ready doesn't need to call
# super() (see SideNode._init).
func _init() -> void:
	super()
	child_order_changed.connect(_queue_layout)
	child_entered_tree.connect(_on_child_entered)
	child_exiting_tree.connect(_on_child_exiting)

# --- Cards ---

## Returns the Card children in child order.
func get_cards() -> Array[Card]:
	return Card.get_child_cards(self)

# --- Card connections ---

# A subclass that connects its own card signals overrides these two and calls
# super(). The cards attached to a card are connected for viewing as they
# enter it: a card's children enter the tree after it and leave before it, so
# a card moving in or out with cards attached connects or disconnects them
# too.
func _on_child_entered(node: Node) -> void:
	var card := node as Card
	if card != null:
		_connect_view(card)
		card.child_entered_tree.connect(_connect_view)
		card.child_exiting_tree.connect(_disconnect_view)

func _on_child_exiting(node: Node) -> void:
	var card := node as Card
	if card != null:
		# So the move doesn't carry on wherever the card goes next.
		_kill_tween(card)
		_disconnect_view(card)
		card.child_entered_tree.disconnect(_connect_view)
		card.child_exiting_tree.disconnect(_disconnect_view)

# Lets `node`, if it is a card, be clicked, long-pressed or right-clicked
# (see the class comment).
func _connect_view(node: Node) -> void:
	var card := node as Card
	if card != null:
		card.pressed.connect(_start_press.bind(card))
		card.released.connect(_end_press.bind(card))
		card.secondary_pressed.connect(_on_card_long_pressed.bind(card))

func _disconnect_view(node: Node) -> void:
	var card := node as Card
	if card != null:
		card.pressed.disconnect(_start_press)
		card.released.disconnect(_end_press)
		card.secondary_pressed.disconnect(_on_card_long_pressed)

# --- Clicks ---

func _start_press(card: Card) -> void:
	_press.start(get_global_mouse_position(), _on_card_long_pressed.bind(card))

func _end_press(card: Card) -> void:
	if _press.end(get_global_mouse_position()):
		_on_card_clicked(card)

# `card` was clicked (or tapped): nothing here, a subclass's own action.
func _on_card_clicked(_card: Card) -> void:
	pass

# `card` was long-pressed or right-clicked: shows it in the viewer, unless it
# is face down. A subclass overriding it calls super().
func _on_card_long_pressed(card: Card) -> void:
	if viewer != null and card.revealed:
		viewer.show_card(card)

# --- Layout ---

# Lays the cards out at the end of the frame. Deferred so several changes in a
# row (cards drawn, a card played and one discarded) are laid out once, after
# a leaving card is gone.
func _queue_layout() -> void:
	if not _layout_queued:
		_layout_queued = true
		_run_layout.call_deferred()

func _run_layout() -> void:
	_layout_queued = false
	_layout_cards()

# Places the cards. Overridden by each zone; call _queue_layout() instead of
# calling this directly.
func _layout_cards() -> void:
	pass

# Stops `card`'s running move, if any, and returns a new tween for its next
# one, easing out so it slows down as it reaches its place.
func _start_tween(card: Card) -> Tween:
	_kill_tween(card)
	var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tweens[card] = tween
	return tween

# Stops the card's running move, if any, leaving it where it is.
func _kill_tween(card: Card) -> void:
	var tween : Tween = _tweens.get(card)
	if tween != null:
		tween.kill()
	_tweens.erase(card)

# Returns the distance between neighbouring card positions: `preferred`, or
# less if `count` cards that far apart would be wider than the Panel, so they
# overlap instead.
func _fit_spacing(preferred: float, card_width: float, count: int) -> float:
	if count <= 1:
		return preferred
	return minf(preferred, (_panel.size.x - card_width) / (count - 1))
