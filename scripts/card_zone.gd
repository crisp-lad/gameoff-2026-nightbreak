## Base class for side nodes that hold cards as child Card nodes (Hand,
## PlayArea).
class_name CardZone extends SideNode

const CARD_SCENE := preload("res://scenes/card.tscn")

var _layout_queued := false

# The area the cards are laid out in. Every zone scene has a Panel child.
@onready var _panel : Control = $Panel

# Connected in _init, not _ready, so a subclass's _ready doesn't need to call
# super() (see SideNode._init).
func _init() -> void:
	super()
	child_order_changed.connect(_queue_layout)

## Returns the Card children in child order.
func get_cards() -> Array[Card]:
	var result : Array[Card] = []
	for child in get_children():
		var card := child as Card
		if card != null:
			result.append(card)
	return result

# Returns a new Card node for `data`, not yet in the tree.
func _new_card(data: CardData) -> Card:
	var card := CARD_SCENE.instantiate() as Card
	card.data = data
	return card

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

# Returns the distance between neighbouring card positions: `preferred`, or
# less if `count` cards that far apart would be wider than the Panel, so they
# overlap instead.
func _fit_spacing(preferred: float, card_width: float, count: int) -> float:
	if count <= 1:
		return preferred
	return minf(preferred, (_panel.size.x - card_width) / (count - 1))
