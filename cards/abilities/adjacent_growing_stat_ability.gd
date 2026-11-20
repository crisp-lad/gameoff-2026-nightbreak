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

## "Rally" for both neighbours, then the {all} icon for the whole row
## ("Rally {all} +1 {day}"): "{sides} Grow ..." doesn't fit on one line next
## to a stat (AbilityText). With Stash (StatModifierAbility.count), a
## whole-row Rally fits only for one stat: "Rally {all} Stash +3 {day}{night}"
## doesn't.
func get_description(card: CardData, shift: Shift.Type) -> String:
	var target := "" if direction == Adjacency.Direction.BOTH else " " + Adjacency.get_text(direction)
	return "Rally%s %s" % [target, get_amount_text(card, shift)]

func _get_auto_stat(_card: CardData, _shift: Shift.Type) -> Stat:
	return Stat.BOTH

func _add_modifier(card: Card, target: Card, modifier: StatModifier, shift: Shift.Type) -> void:
	add_permanent(target, modifier, get_affected_stat(card.data, shift))
