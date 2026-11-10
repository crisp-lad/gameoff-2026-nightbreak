## Cards in the hand are its child Card nodes.
class_name Hand extends CardZone

## Emitted when a modifier changes the hand size. `size` is the new value of
## get_hand_size().
signal hand_size_changed(size: int)

const CARD_SCENE := preload("res://scenes/card.tscn")

## Number of cards the hand holds before modifiers. Use get_hand_size() for
## the current value.
@export var hand_size : int = 3
## The deck this hand draws from. Set in the scene.
@export var deck : Deck

# Changes to the hand size from abilities. Each one is a unique object, so
# removing one (even twice) never removes a change from another source.
var _size_modifiers : Array[StatModifier] = []

func _ready() -> void:
	EventBus.turn_started.connect(_on_turn_started)

## Returns the player's hand, or null if there is none. Only the player has a
## hand; the monster never does.
static func get_player_hand() -> Hand:
	return SideNode.find(Hand, Side.Type.PLAYER) as Hand

## Draws from `deck` until the hand is full or the deck is empty. Never
## discards if the hand already holds more.
func draw_to_hand_size() -> void:
	while draw_card():
		pass

## Draws one card from `deck` into the hand. The hand size is a hard cap, so
## this returns false without drawing if the hand is full, and also if there
## is no deck or it is empty. Every card entering a hand must go through here
## (or check is_full()) so the cap holds.
func draw_card() -> bool:
	if deck == null or is_full():
		return false
	var data := deck.draw_card()
	if data == null:
		return false
	var card := CARD_SCENE.instantiate() as Card
	card.data = data
	add_child(card)
	return true

## True if the hand holds get_hand_size() cards or more. It can hold more
## when the hand size shrinks; no cards are discarded then.
func is_full() -> bool:
	return get_cards().size() >= get_hand_size()

## Returns the hand size including modifiers, never below 0. It is the most
## cards the hand can be filled to.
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

func _on_turn_started(p_side: Side.Type) -> void:
	if p_side == side:
		draw_to_hand_size()
