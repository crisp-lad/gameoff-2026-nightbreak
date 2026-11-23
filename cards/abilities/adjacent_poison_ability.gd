## Gives the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), on-hit Poison, like PoisonAbility
## does for its own card. `direction` picks the creatures
## (AdjacentStatModifierAbility). A persistent card's (CREATURE or MODIFIER)
## on-hit Poison lasts for the shift it triggered in and is removed from them
## when this card leaves play. An INSTANCE's is permanent.
class_name AdjacentPoisonAbility extends AdjacentStatModifierAbility

func _create_modifier() -> StatModifier:
	return OnHit.new(OnHit.Status.POISON, amount)
