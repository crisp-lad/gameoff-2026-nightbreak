## Grows this card's own pierce (or, for a card attached to a creature, the
## creature's) by `amount` every time it triggers, like GrowingStatAbility
## does for its stat: the pierce is kept across shifts, so each trigger adds
## to the last. Only the pierce of the shift it triggers in grows
## (Piercing.counts_in_its_shift_only()), so a day trigger grows the day
## pierce. It lasts while the card is in play and starts over if it is played
## again.
class_name GrowingPierceAbility extends GrowingStatAbility

func _create_modifier() -> StatModifier:
	return Piercing.new(amount)
