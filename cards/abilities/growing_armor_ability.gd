## Grows this card's own armor (or, for a card attached to a creature, the
## creature's) by `amount` every time it triggers, like GrowingStatAbility
## does for its stat: the armor is kept across shifts, so each trigger adds to
## the last. `stat` picks the shift(s) the armor counts in; AUTO grows both.
## It lasts while the card is in play and starts over if it is played again.
class_name GrowingArmorAbility extends GrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "armor")

func _create_modifier() -> StatModifier:
	return Armor.new(amount)
