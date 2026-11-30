## A single change to a card's thorns (held by Card) for one shift: every
## attack that damages the card in that shift deals `amount` damage back to
## the attacker. Thorns count only in the shift their ability triggered in
## (counts_in_its_shift_only()), from an INSTANCE or a Grow ability too (Card.get_thorns(), Combat). Like OnHit, it is a StatModifier
## so that thorns abilities can add and remove it exactly like stat changes
## (StatModifierAbility), but it never counts towards a stat (CardEffects).
class_name Thorns extends StatModifier

func get_effect_name() -> String:
	return "thorns"

## The thorns icon, drawn before the word: "+1 {thorns} thorns".
func get_token() -> String:
	return "{thorns}"

func counts_in_its_shift_only() -> bool:
	return true
