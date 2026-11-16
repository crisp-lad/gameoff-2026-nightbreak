## Grows the armor of the creature(s) next to this one in its play area by
## `amount` every time it triggers, like AdjacentGrowingStatAbility does for
## their stats: the armor is kept across shifts, so each trigger adds to the
## last. `direction` picks the neighbour(s) and `stat` the shift(s) the armor
## counts in; AUTO grows both. If this card is persistent (CREATURE or
## MODIFIER), the armor is removed from the neighbours when this card leaves
## play. If it is an INSTANCE, the armor is permanent.
class_name AdjacentGrowingArmorAbility extends AdjacentGrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_armor_text(get_affected_stat(card, shift))

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
