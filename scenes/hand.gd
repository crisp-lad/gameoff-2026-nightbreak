class_name Hand extends Node2D

## Emitted when a modifier changes the hand size. `size` is the new value of
## get_hand_size().
signal hand_size_changed(size: int)

const GROUP := &"hands"

@export var side : Side.Type
## Number of cards the hand holds before modifiers. Use get_hand_size() for
## the current value.
@export var hand_size : int = 3

# Changes to the hand size from abilities. Each one is a unique object, so
# removing one (even twice) never removes a change from another source.
var _size_modifiers : Array[StatModifier] = []

func _ready() -> void:
	add_to_group(GROUP)

## Returns the hand for `side`, or null if that side has no hand.
static func get_for_side(tree: SceneTree, p_side: Side.Type) -> Hand:
	for node in tree.get_nodes_in_group(GROUP):
		var hand := node as Hand
		if hand != null and hand.side == p_side:
			return hand
	return null

## Returns the hand size including modifiers, never below 0.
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
