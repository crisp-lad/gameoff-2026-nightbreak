## Changes the hand size of this card's side (the side of its play area) by
## `amount`. Use a negative value to reduce it. If this card is persistent
## (CREATURE or MODIFIER), the change only lasts for the shift and while this
## card stays in play. If it is an INSTANCE, the change is permanent. Does
## nothing if that side has no hand.
class_name HandSizeAbility extends Ability

## Amount added to the hand size. Use a negative value to reduce it.
@export var amount : int = 1

func trigger_ability(card: Card, _shift: Shift.Type) -> void:
	var play_area := card.get_parent() as PlayArea
	if play_area == null:
		return
	var hand := Hand.get_for_side(card.get_tree(), play_area.side)
	if hand == null:
		return
	var modifier := StatModifier.new(amount)
	hand.add_size_modifier(modifier)
	if not card.data.is_persistent():
		return

	# This ability resource is shared between cards, so the signal connections
	# hold the per-card state. A lambda is used instead of bind(): callables
	# that differ only in their bound arguments count as the same connection,
	# so a second trigger could fail to connect. Removing twice is harmless.
	# `hand` is held as a WeakRef because Godot logs an error when a lambda
	# runs after one of its captured objects was freed.
	var hand_ref : WeakRef = weakref(hand)
	var remove := func() -> void:
		var current := hand_ref.get_ref() as Hand
		if current != null:
			current.remove_size_modifier(modifier)
	card.tree_exiting.connect(remove, CONNECT_ONE_SHOT)
	# Connections made while `shifted` is being emitted are not called until
	# the next shift.
	EventBus.shifted.connect(remove.unbind(1), CONNECT_ONE_SHOT)
