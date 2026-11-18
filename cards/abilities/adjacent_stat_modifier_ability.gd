## Changes the stat of the creature(s) next to this one in its play area
## (next to the creature it is attached to, for a MODIFIER or an INSTANCE),
## instead of this card's own stat. Uses `amount` and `stat` from
## StatModifierAbility. If this card is persistent (CREATURE or MODIFIER), the
## modifier only lasts for the shift and while this card stays in play: it is removed from the neighbours
## when this card leaves. If it is an INSTANCE, the modifier is permanent.
class_name AdjacentStatModifierAbility extends StatModifierAbility

enum Direction { LEFT, RIGHT, BOTH }

## Which neighbour(s) the modifier is applied to.
@export var direction : Direction = Direction.BOTH

func get_description(card: CardData, shift: Shift.Type) -> String:
	return "%s %+d %s" % [get_direction_text(), amount, get_affected_text(card, shift)]

## Names the neighbour(s) `direction` picks, for descriptions: an arrow
## icon (AbilityText), e.g. "{left} +1 {day}".
func get_direction_text() -> String:
	match direction:
		Direction.LEFT: return "{left}"
		Direction.RIGHT: return "{right}"
	return "{sides}"

func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	var targets : Array[Card] = []
	var index := row.find(anchor)
	if index == -1:
		return targets
	var offsets : Array[int] = []
	match direction:
		Direction.LEFT: offsets = [-1]
		Direction.RIGHT: offsets = [1]
		Direction.BOTH: offsets = [-1, 1]
	for offset in offsets:
		var target := index + offset
		if target >= 0 and target < row.size():
			targets.append(row[target])
	return targets
