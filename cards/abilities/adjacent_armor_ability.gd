## Gives the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), `amount` armor,
## like ArmorAbility does for its own card. `direction` picks the creatures
## (AdjacentStatModifierAbility) and `stat` the shift(s) the armor counts in.
## A persistent card's (CREATURE or MODIFIER) armor lasts for the shift it
## triggered in and is removed from them when this card leaves play.
## An INSTANCE's armor is permanent.
class_name AdjacentArmorAbility extends AdjacentStatModifierAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "armor")

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
