## Gives this card (or, for a card attached to a creature, the creature)
## on-hit Frail: every hit its attacks land in the shift this ability
## triggers in gives the defender `amount` Frail stacks (Frail: -1 damage in
## that shift each), even a hit its armor blocks. An on-hit ability (OnHit):
## it works like StatModifierAbility, and lasts for that shift while the card
## stays in play from a CREATURE or MODIFIER, for good in every later shift
## of that kind from an INSTANCE.
class_name FrailAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return OnHit.new(OnHit.Status.FRAIL, amount)
