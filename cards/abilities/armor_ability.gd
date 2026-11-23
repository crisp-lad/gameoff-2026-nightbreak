## Gives this card (or, for a card attached to a creature, the creature)
## `amount` armor: every attack on it deals that much less damage, never below
## 0 (Card.get_armor(), Combat). Works like StatModifierAbility, except that
## `stat` picks the shift(s) the armor counts in instead of a stat. AUTO: the
## shift it triggers in for a CREATURE or MODIFIER, whose armor only lasts for
## that shift and while the card stays in play; both shifts for an INSTANCE,
## whose armor is permanent. A persistent card's armor is gone before the
## other shift comes, so DAY or NIGHT on it only works in that shift's slot.
## `amount` is never negative on an armor ability (tests/test_card_data.gd
## checks the card files): a card loses armor through Brittle (OnHit).
class_name ArmorAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
