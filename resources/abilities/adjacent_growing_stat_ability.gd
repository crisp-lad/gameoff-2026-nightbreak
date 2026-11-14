## Grows the stat of the card(s) next to this one in its play area by
## `amount` every time it triggers, like GrowingStatAbility does for its own
## card: the change is kept across shifts, so each trigger adds to the last.
## `direction` picks the neighbour(s) and `stat` (from StatModifierAbility)
## which of their stats grow; AUTO grows both.
## If this card is persistent (CREATURE or MODIFIER), the growth is removed
## from the neighbours when this card leaves play. If it is an INSTANCE, the
## growth is permanent.
class_name AdjacentGrowingStatAbility extends AdjacentStatModifierAbility

func get_description(card: CardData, shift: Shift.Type) -> String:
	return "Grow %s %+d %s" % [get_direction_text(), amount,
			get_stat_text(get_affected_stat(card, shift))]

func _get_auto_stat(_card: CardData, _shift: Shift.Type) -> Stat:
	return Stat.BOTH

func _add_modifier(card: Card, target: Card, modifier: StatModifier, shift: Shift.Type) -> void:
	add_permanent(target, modifier, get_affected_stat(card.data, shift))
