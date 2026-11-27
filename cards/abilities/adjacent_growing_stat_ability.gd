## Grows the stat of the cards next to this one in its play area (or of every
## creature in its row, itself included) by `amount` every time it triggers, like
## GrowingStatAbility does for its own card: the change is kept across
## shifts, so each trigger adds to the last, and a creature played next to
## it grows at once, once for that trigger (Ability._affect_targets()).
## `direction` picks the creatures (Adjacency) and `stat` (from
## StatModifierAbility) which of their stats grow; AUTO grows both.
## If this card is persistent (CREATURE or MODIFIER), the growth is removed
## from the creatures when this card leaves play. If it is an INSTANCE, the
## growth is permanent.
class_name AdjacentGrowingStatAbility extends AdjacentStatModifierAbility

## The creatures' icon, then Grow, as for its own card: "{sides} Grow +1 {day}"
## for both neighbours, "{all} Grow +1 {day}" for the whole row.
func get_description(card: CardData, shift: Shift.Type) -> String:
	return "%s Grow %s" % [Adjacency.get_text(direction), get_amount_text(card, shift)]

func is_growing() -> bool:
	return true

func _get_auto_stat(_card: CardData, _shift: Shift.Type) -> Stat:
	return Stat.BOTH

func _add_modifier(card: Card, target: CreatureStats, modifier: StatModifier, shift: Shift.Type) -> void:
	add_permanent(target, modifier, get_affected_stat(card.data, shift))
