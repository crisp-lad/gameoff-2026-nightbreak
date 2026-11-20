## A single change to a card's thorns (held by Card) for one shift: every
## attack that damages the card in that shift deals `amount` damage back to
## the attacker (Card.get_thorns(), Combat). Like Armor, it is a StatModifier
## so that thorns abilities can add and remove it exactly like stat changes
## (StatModifierAbility), but it never counts towards a stat (CardEffects).
class_name Thorns extends StatModifier

func get_effect_name() -> String:
	return "thorns"
