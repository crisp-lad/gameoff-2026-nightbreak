## A single change to a card's poison (held by Card) for one shift: each time
## a growing poison ability triggers on the card, it takes damage equal to
## all its poison then (Card.get_poison(), GrowingPoisonAbility). Like Thorns,
## it is a StatModifier so that the growing poison abilities can add and
## remove it exactly like stat changes (StatModifierAbility), but it never
## counts towards a stat (CardEffects).
class_name Poison extends StatModifier

func get_effect_name() -> String:
	return "poison"
