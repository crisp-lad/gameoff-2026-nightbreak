## A single gain in a card's full life (CreatureStats.get_max_life()), from
## the life abilities (LifeAbility, AdjacentLifeAbility). Life is the same in
## both shifts, so it always counts in both (counts_in_both_shifts()), and it
## only ever adds (is_gain_only()). When it goes (its source leaves play, or a
## persistent card's shift ends), it takes as much damage with it: the life
## it gave takes damage first, so losing it never kills (CreatureStats). Like
## Thorns, it is a StatModifier so that the life abilities can add and remove
## it exactly like stat changes (StatModifierAbility), but it never counts
## towards a stat (CardEffects).
class_name Life extends StatModifier

func get_effect_name() -> String:
	return "life"

func counts_in_both_shifts() -> bool:
	return true

func is_gain_only() -> bool:
	return true
