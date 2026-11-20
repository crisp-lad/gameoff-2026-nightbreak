## Gives this card (or, for a card attached to a creature, the creature)
## `amount` thorns: every attack that damages it deals that much damage back
## to the attacker (Card.get_thorns(), Combat). Works like ArmorAbility:
## `stat` picks the shift(s) the thorns count in. AUTO: the shift it triggers
## in for a CREATURE or MODIFIER, whose thorns only last for that shift and
## while the card stays in play; both shifts for an INSTANCE, whose thorns
## are permanent.
class_name ThornsAbility extends StatModifierAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "thorns")

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
