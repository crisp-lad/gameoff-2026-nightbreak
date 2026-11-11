## Changes the stat of the card(s) next to this one in its play area, instead
## of this card's own stat. Uses `amount` from StatModifierAbility. If this
## card is persistent (CREATURE or MODIFIER), the modifier only lasts for the
## shift and while this card stays in play: it is removed from the neighbours
## when this card leaves. If it is an INSTANCE, the modifier is permanent.
class_name AdjacentStatModifierAbility extends StatModifierAbility

enum Direction { LEFT, RIGHT, BOTH }

## Which neighbour(s) the modifier is applied to.
@export var direction : Direction = Direction.BOTH

func get_description() -> String:
	return "%+d stat to %s" % [amount, get_direction_text()]

## Names the neighbour(s) `direction` picks, for descriptions.
func get_direction_text() -> String:
	match direction:
		Direction.LEFT: return "left card"
		Direction.RIGHT: return "right card"
	return "adjacent cards"

# Changes the neighbours' stats, not this card's, so it works on any card type.
static func needs_stats() -> bool:
	return false

func _get_targets(card: Card) -> Array[Card]:
	var targets : Array[Card] = []
	var play_area := card.get_parent() as PlayArea
	if play_area == null:
		return targets
	var offsets : Array[int] = []
	match direction:
		Direction.LEFT: offsets = [-1]
		Direction.RIGHT: offsets = [1]
		Direction.BOTH: offsets = [-1, 1]
	for offset in offsets:
		var target := play_area.get_card_beside(card, offset)
		if target != null:
			targets.append(target)
	return targets
