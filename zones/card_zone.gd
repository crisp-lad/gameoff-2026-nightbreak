## Base class for side nodes that hold cards as child Card nodes (Hand,
## PlayArea). Clicking one of its face-up cards (a press and release close
## together) shows it large in `viewer`, with the cards attached to it
## (CardViewer.show_card()): on a phone nothing can be hovered and cards are
## small, so this is how cards are read there. Clicking a card attached to
## one of its cards shows that card alone: it has no cards attached itself.
## A press a subclass has used for something else (_use_press(), e.g. a long
## press in PlayArea) shows nothing on its release.
class_name CardZone extends SideNode

## Shows a clicked card. A fixed pairing set in the game scene; without one,
## clicking a card shows nothing.
@export var viewer : CardViewer

## How far the mouse may move between the press and the release for them to
## still count as a click on a card, not a drag.
const CLICK_DISTANCE := 16.0

var _layout_queued := false
# The running move of each card (_start_tween()), killed before starting a
# new one so two tweens never fight over the same card.
var _tweens : Dictionary[Card, Tween] = {}
# Where the mouse was last pressed on one of the zone's cards.
var _press_position := Vector2.ZERO
# True once the last press on one of the zone's cards was used for something
# else than viewing (_use_press()).
var _press_used := false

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

# A subclass that connects its own card signals overrides these two (or
# _connect_view() and _disconnect_view(), for attached cards too) and calls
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

# Lets `node`, if it is a card, be clicked to view it (_view_if_clicked()).
func _connect_view(node: Node) -> void:
	var card := node as Card
	if card != null:
		card.pressed.connect(_remember_press)
		card.released.connect(_view_if_clicked.bind(card))

func _disconnect_view(node: Node) -> void:
	var card := node as Card
	if card != null:
		card.pressed.disconnect(_remember_press)
		card.released.disconnect(_view_if_clicked)

# --- Viewing ---

func _remember_press() -> void:
	_press_position = get_global_mouse_position()
	_press_used = false

# Keeps the release of the press going on from showing the card.
func _use_press() -> void:
	_press_used = true

# True while the mouse is still within CLICK_DISTANCE of where the last press
# on a card was.
func _is_near_press() -> bool:
	return get_global_mouse_position().distance_to(_press_position) <= CLICK_DISTANCE

# Shows `card` in the viewer if it was clicked rather than dragged, unless it
# is face down or the press was used (_use_press()).
func _view_if_clicked(card: Card) -> void:
	if viewer == null or not card.revealed or _press_used:
		return
	if _is_near_press():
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
