## Grows the stat of the card(s) next to this one in its play area by
## `amount` every time it triggers, like GrowingStatAbility does for its own
## card: the change is kept across shifts, so each trigger adds to the last.
## `direction` picks the neighbour(s) and `stat` which of their stats grow.
## If this card is persistent (CREATURE or MODIFIER), the growth is removed
## from the neighbours when this card leaves play. If it is an INSTANCE, the
## growth is permanent.
class_name AdjacentGrowingStatAbility extends AdjacentStatModifierAbility

## Which of the neighbours' stats grow.
@export var stat : GrowingStatAbility.Stat = GrowingStatAbility.Stat.BOTH

func get_description() -> String:
	return "Grow %s %+d %s" % [get_direction_text(), amount, GrowingStatAbility.get_stat_text(stat)]

func _add_modifier(_card: Card, target: Card, modifier: StatModifier, _shift: Shift.Type) -> void:
	GrowingStatAbility.add_growth(target, modifier, stat)
