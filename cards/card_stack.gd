## Lays out the cards attached to its card (Card.get_attached_cards()): stacks
## them behind it, each sticking out a little further above it, the most
## recently attached closest, and spreads the stack out while the card or one
## of its attached cards is hovered (Card.is_hovered()), squeezing it back
## once none is. A hovered attached card is drawn in front of the card and of
## the other attached cards instead, so it can be read.
##
## A child of Card (card.tscn). It lays out again whenever the card's children
## change; the card tells it when a hover in its stack starts or ends
## (on_hover_changed()) and reads how far each card sticks out
## (get_offset()) to decide where an attached card takes the mouse.
class_name CardStack extends Node

## How far each attached card sticks out above the card in front of it while
## the stack is spread out (hovered), so the top of every attached card shows.
const ATTACHED_OFFSET := 40.0
## How far the whole stack sticks out above the card while it is squeezed
## together (not hovered), however many cards it holds (get_offset()).
const MAX_ATTACHED_HEIGHT := 20.0
## How long the stack takes to spread out or squeeze back.
const EXPAND_DURATION := 0.15

@onready var _card := get_parent() as Card

# How far the stack is spread out: 0 squeezed into MAX_ATTACHED_HEIGHT, 1 each
# card sticking out ATTACHED_OFFSET. Changed only by _update_expansion().
var _expansion := 0.0:
	set(value):
		_expansion = value
		layout()
# Whether the stack is spreading out (or spread), and the tween moving
# _expansion there.
var _expanded := false
var _tween : Tween

# --- Lifecycle ---

func _ready() -> void:
	_card.child_order_changed.connect(layout)
	_card.child_order_changed.connect(_on_attached_changed)

# --- Layout ---

## How far each attached card sticks out above the card in front of it.
## Squeezed together, the whole stack sticks out MAX_ATTACHED_HEIGHT; spread
## out (hovered), each card sticks out ATTACHED_OFFSET, and it eases between
## the two (_expansion).
func get_offset() -> float:
	var count := _card.get_attached_cards().size()
	if count == 0:
		return ATTACHED_OFFSET
	var height := lerpf(MAX_ATTACHED_HEIGHT, ATTACHED_OFFSET * count, _expansion)
	return minf(ATTACHED_OFFSET, height / count)

## Places the attached cards behind the card, each get_offset() further up
## than the one in front, and the hovered one in front of them all.
func layout() -> void:
	var attached := _card.get_attached_cards()
	var offset := get_offset()
	for i in attached.size():
		var card := attached[i]
		var hovered := card.is_hovered()
		card.show_behind_parent = not hovered
		card.z_index = 1 if hovered else 0
		card.position = Vector2(0.0, -offset * (attached.size() - i))

# --- Expansion ---

## Called when the card or one of its attached cards starts or stops being
## hovered: brings a hovered attached card in front, and spreads out or
## squeezes back the stack.
func on_hover_changed() -> void:
	layout()
	# Deferred: moving the mouse from the card onto one of its attached cards
	# ends one hover and starts the other in the same frame, and the stack
	# should stay spread out rather than start to squeeze back.
	_update_expansion.call_deferred()

# A hovered card that leaves spreads the stack no more. Not while the card is
# out of the tree: a card being freed has left it before its children are
# freed, and a card out of play has no attached cards.
func _on_attached_changed() -> void:
	if is_inside_tree():
		_update_expansion()

# Spreads the stack out while the card or one of its attached cards is
# hovered, and squeezes it back together once none is, with a tween.
func _update_expansion() -> void:
	var expanded := _card.is_hovered() \
			or _card.get_attached_cards().any(func(card: Card) -> bool: return card.is_hovered())
	if expanded == _expanded or not is_inside_tree():
		return
	_expanded = expanded
	if _tween != null:
		_tween.kill()
	var target := 1.0 if expanded else 0.0
	if not Animations.enabled:
		_expansion = target
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"_expansion", target, EXPAND_DURATION)
