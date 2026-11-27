## Grows the thorns of the creatures next to this one in its play area (or of
## every creature in its row, itself included) by `amount` every time it
## triggers, like AdjacentGrowingStatAbility does for their stats: the thorns are
## kept across shifts, so each trigger adds to the last. `direction` picks the
## creatures. Only the thorns of the shift it triggers in grow
## (Thorns.counts_in_its_shift_only()). If
## this card is persistent (CREATURE or MODIFIER), the thorns are removed from
## them when this card leaves play. If it is an INSTANCE, they are permanent.
class_name AdjacentGrowingThornsAbility extends AdjacentGrowingStatAbility

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
