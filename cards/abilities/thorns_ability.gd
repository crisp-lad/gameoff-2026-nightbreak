## Gives this card (or, for a card attached to a creature, the creature)
## `amount` thorns: every attack on it deals that much damage back to the
## attacker, even one its armor blocks (Card.get_thorns(), Combat). Works like ArmorAbility:
## `stat` picks the shift(s) the thorns count in. AUTO: the shift it triggers
## in for a CREATURE or MODIFIER, whose thorns only last for that shift and
## while the card stays in play; both shifts for an INSTANCE, whose thorns
## are permanent.
class_name ThornsAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
