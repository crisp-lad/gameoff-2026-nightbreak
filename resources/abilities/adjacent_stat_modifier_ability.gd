## Changes the stat of the card(s) next to this one in its play area, instead
## of this card's own stat. Uses `amount` from StatModifierAbility. If this
## card is persistent (CREATURE or MODIFIER), the modifier only lasts for the
## shift and while this card stays in play: it is removed from the neighbours
## when this card leaves. If it is an INSTANCE, the modifier is permanent.
class_name AdjacentStatModifierAbility extends StatModifierAbility

enum Direction { LEFT, RIGHT, BOTH }

## Which neighbour(s) the modifier is applied to.
@export var direction : Direction = Direction.BOTH

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	var play_area := card.get_parent() as PlayArea
	if play_area == null:
		return
	for target in get_targets(card, play_area):
		var modifier := _apply_to(card, target, shift)
		if card.data.is_persistent():
			# Remove the buff when `card` leaves play. This ability resource is
			# shared between cards, so the signal connection holds the per-card
			# state. A lambda is used instead of bind(): callables that differ
			# only in their bound arguments count as the same connection, so a
			# second trigger on the same target (e.g. in the next shift) would
			# fail to connect. Removing twice is harmless. `target` is held as a
			# WeakRef because Godot logs an error when a lambda runs after one of
			# its captured objects was freed.
			var target_ref : WeakRef = weakref(target)
			var remove := func() -> void:
				var current := target_ref.get_ref() as Card
				if current != null:
					current.remove_modifier(modifier)
			card.tree_exiting.connect(remove, CONNECT_ONE_SHOT)

func get_targets(card: Card, play_area: PlayArea) -> Array[Card]:
	var offsets : Array[int] = []
	match direction:
		Direction.LEFT: offsets = [-1]
		Direction.RIGHT: offsets = [1]
		Direction.BOTH: offsets = [-1, 1]
	var targets : Array[Card] = []
	for offset in offsets:
		var target := play_area.get_card_beside(card, offset)
		if target != null:
			targets.append(target)
	return targets
