## Grows this card's own thorns (or, for a card attached to a creature, the
## creature's) by `amount` every time it triggers, like GrowingStatAbility
## does for its stat: the thorns are kept across shifts, so each trigger adds to
## the last. Only the thorns of the shift it triggers in grow
## (Thorns.counts_in_its_shift_only()), so a day trigger grows the day thorns.
## They last while the card is in play and start over if it is played again.
class_name GrowingThornsAbility extends GrowingStatAbility

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
