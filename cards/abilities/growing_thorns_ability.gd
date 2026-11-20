## Grows this card's own thorns (or, for a card attached to a creature, the
## creature's) by `amount` every time it triggers, like GrowingArmorAbility
## does for armor: the thorns are kept across shifts, so each trigger adds to
## the last. `stat` picks the shift(s) the thorns count in; AUTO grows both.
## They last while the card is in play and start over if it is played again.
class_name GrowingThornsAbility extends GrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "thorns")

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
