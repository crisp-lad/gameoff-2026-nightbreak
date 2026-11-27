## Gives the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), `amount` more full life, like
## LifeAbility does for its own card. `direction` picks the creatures
## (AdjacentStatModifierAbility). A persistent card's (CREATURE or MODIFIER)
## gain lasts for the shift it triggered in and goes from them when this card
## leaves play, taking as much damage with it (CreatureStats). An INSTANCE's
## is permanent.
class_name AdjacentLifeAbility extends AdjacentStatModifierAbility

func _create_modifier() -> StatModifier:
	return Life.new(amount)
