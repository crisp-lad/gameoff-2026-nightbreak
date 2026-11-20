## Gives this card (or, for a card attached to a creature, the creature)
## `amount` armor: every attack on it deals that much less damage, never below
## 0 (Card.get_armor(), Combat). Works like StatModifierAbility, except that
## `stat` picks the shift(s) the armor counts in instead of a stat. AUTO: the
## shift it triggers in for a CREATURE or MODIFIER, whose armor only lasts for
## that shift and while the card stays in play; both shifts for an INSTANCE,
## whose armor is permanent. A persistent card's armor is gone before the
## other shift comes, so DAY or NIGHT on it only works in that shift's slot.
class_name ArmorAbility extends StatModifierAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "armor")

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
