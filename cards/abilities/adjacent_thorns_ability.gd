## Gives the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), `amount` thorns, like ThornsAbility
## does for its own card. `direction` picks the creatures
## (AdjacentStatModifierAbility) and `stat` the shift(s) the thorns count in.
## A persistent card's (CREATURE or MODIFIER) thorns last for the shift it
## triggered in and are removed from them when this card leaves play. An
## INSTANCE's thorns are permanent.
class_name AdjacentThornsAbility extends AdjacentStatModifierAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "thorns")

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
