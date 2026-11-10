## Changes the hand size of this card's side (the side of its play area) by
## `amount`. Use a negative value to reduce it. The change only lasts while
## this card stays in play. Does nothing if that side has no hand.
class_name HandSizeAbility extends Ability

## Amount added to the hand size. Use a negative value to reduce it.
@export var amount : int = 1
## If true, the change is also removed when the shift changes. If false, it
## lasts until this card leaves play.
@export var lasts_until_shift_change := true

func trigger_ability(card: Card, _shift: Shift.Type) -> void:
	var play_area := card.get_parent() as PlayArea
	if play_area == null:
		return
	var hand := Hand.get_for_side(card.get_tree(), play_area.side)
	if hand == null:
		return
	var modifier := StatModifier.new(amount)
	hand.add_size_modifier(modifier)

	# This ability resource is shared between cards, so the signal connections
	# hold the per-card state. A lambda is used instead of bind(): callables
	# that differ only in their bound arguments count as the same connection,
	# so a second trigger could fail to connect. Removing twice is harmless.
	var remove := func() -> void:
		if is_instance_valid(hand):
			hand.remove_size_modifier(modifier)
	card.tree_exiting.connect(remove, CONNECT_ONE_SHOT)
	if lasts_until_shift_change:
		# Connections made while `shifted` is being emitted are not called
		# until the next shift.
		EventBus.shifted.connect(remove.unbind(1), CONNECT_ONE_SHOT)
