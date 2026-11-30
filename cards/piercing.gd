## A single piercing on a card (held by Card) for one shift: the card's
## attacks in that shift ignore up to `amount` of the defender's armor
## (CreatureStats.get_pierce(), get_hit_damage(), Combat). Piercings add up.
## Pierce counts only in the shift its ability triggered in
## (counts_in_its_shift_only()), from an INSTANCE or a Grow ability too.
## Like Thorns, it is a StatModifier so that the pierce abilities
## (PierceAbility, GrowingPierceAbility) can add and remove it exactly like
## stat changes (StatModifierAbility), but it never counts towards a stat
## (CardEffects).
class_name Piercing extends StatModifier

func get_effect_name() -> String:
	return "Pierce"

## The pierce icon, drawn before the keyword: "{pierce} Pierce +2".
func get_token() -> String:
	return "{pierce}"

func counts_in_its_shift_only() -> bool:
	return true
