## Gives this card (or, for a card attached to a creature, the creature)
## on-hit Poison: every hit its attacks land in the shift this ability
## triggers in gives the defender `amount` Poison stacks in that shift
## (Poison: damage at the end of every round of that shift), even a hit its
## armor blocks. An on-hit ability
## (OnHit): it works like StatModifierAbility, and lasts for that shift while
## the card stays in play from a CREATURE or MODIFIER, for good in every
## later shift of that kind from an INSTANCE.
class_name PoisonAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return OnHit.new(OnHit.Status.POISON, amount)
