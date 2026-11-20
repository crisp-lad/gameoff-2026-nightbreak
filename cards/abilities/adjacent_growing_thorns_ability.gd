## Grows the thorns of the creatures next to this one in its play area (or of
## every creature in its row, itself included) by `amount` every time it
## triggers, like AdjacentGrowingArmorAbility does for armor: the thorns are
## kept across shifts, so each trigger adds to the last. `direction` picks the
## creatures and `stat` the shift(s) the thorns count in; AUTO grows both. If
## this card is persistent (CREATURE or MODIFIER), the thorns are removed from
## them when this card leaves play. If it is an INSTANCE, they are permanent.
class_name AdjacentGrowingThornsAbility extends AdjacentGrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "thorns")

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
