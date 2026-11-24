## Gives the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), `amount` thorns, like ThornsAbility
## does for its own card. `direction` picks the creatures
## (AdjacentStatModifierAbility). The thorns count only in the shift it
## triggered in (Thorns.counts_in_its_shift_only()). A persistent card's
## (CREATURE or MODIFIER) thorns last for that shift and are removed from
## them when this card leaves play. An INSTANCE's are permanent, in every
## later shift of that kind.
class_name AdjacentThornsAbility extends AdjacentStatModifierAbility

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
