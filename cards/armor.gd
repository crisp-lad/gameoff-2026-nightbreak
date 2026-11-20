## A single change to a card's armor (held by Card) for one shift: every attack
## on the card in that shift deals `amount` less damage, never below 0
## (Card.get_hit_damage(), Combat). A negative `amount` makes the card
## brittle instead: every attack that damages it deals that much more. The
## card's armor is the sum of its Armors, so armor and brittleness cancel
## out (Card.get_armor()). It is a StatModifier so that armor
## abilities can add and remove it exactly like stat changes (StatModifierAbility),
## but it never counts towards a stat (CardEffects).
class_name Armor extends StatModifier

## "armor", or "brittle" when negative.
func get_effect_name() -> String:
	return "brittle" if amount < 0 else "armor"

## A negative amount is shown as positive brittleness ("+2 brittle").
func get_shown_amount() -> int:
	return absi(amount)
