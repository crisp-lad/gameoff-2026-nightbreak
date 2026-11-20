## Changes the stat of the creatures next to this one in its play area (next
## to the creature it is attached to, for a MODIFIER or an INSTANCE) instead
## of its own, or of every creature in its row, its own included. Uses
## `amount` and `stat` from StatModifierAbility. If this card is persistent
## (CREATURE or MODIFIER), the modifier only lasts for the shift and while
## this card stays in play: it is removed from the targets when this card
## leaves. If it is an INSTANCE, the modifier is permanent.
class_name AdjacentStatModifierAbility extends StatModifierAbility

## BOTH: the creatures on both sides. ALL: every creature in the row, the
## anchor (this card, or the creature it is attached to) included.
enum Direction { BOTH, ALL }

## Which creatures the modifier is applied to.
@export var direction : Direction = Direction.BOTH

func get_description(card: CardData, shift: Shift.Type) -> String:
	return "%s %+d %s" % [get_direction_text(), amount, get_affected_text(card, shift)]

## Names the creatures `direction` picks, for descriptions: an icon
## (AbilityText), e.g. "{sides} +1 {day}" or "{all} +1 {day}".
func get_direction_text() -> String:
	return "{all}" if direction == Direction.ALL else "{sides}"

## The anchor's neighbours, or every creature in `row`, the anchor included.
func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	var targets : Array[Card] = []
	var index := row.find(anchor)
	if index == -1:
		return targets
	if direction == Direction.ALL:
		return row.duplicate()
	for target : int in [index - 1, index + 1]:
		if target >= 0 and target < row.size():
			targets.append(row[target])
	return targets
