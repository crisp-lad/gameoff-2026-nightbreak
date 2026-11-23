## A single change to a card's armor (held by Card) for one shift: every attack
## on the card in that shift deals `amount` less damage, never below 0
## (Card.get_hit_damage(), Combat). The card's armor is the sum of its Armors,
## less its Brittle stacks, never below 0 (Card.get_armor()). It is a
## StatModifier so that armor abilities can add and remove it exactly like
## stat changes (StatModifierAbility), but it never counts towards a stat
## (CardEffects).
class_name Armor extends StatModifier

func get_effect_name() -> String:
	return "armor"
