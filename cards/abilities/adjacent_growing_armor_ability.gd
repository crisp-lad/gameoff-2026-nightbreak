## Grows the armor of the creatures next to this one in its play area (or of
## every creature in its row, itself included) by
## `amount` every time it triggers, like AdjacentGrowingStatAbility does for
## their stats: the armor is kept across shifts, so each trigger adds to the
## last. `direction` picks the creatures and `stat` the shift(s) the armor
## counts in; AUTO grows both. If this card is persistent (CREATURE or
## MODIFIER), the armor is removed from them when this card leaves
## play. If it is an INSTANCE, the armor is permanent.
class_name AdjacentGrowingArmorAbility extends AdjacentGrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "armor")

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
