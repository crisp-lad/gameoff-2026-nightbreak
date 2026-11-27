## Heals the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row (itself included), to full life, like HealAbility does
## for its own card. `direction` picks the creatures (Adjacency). A monster
## has only one creature, so it has no use for BOTH.
class_name AdjacentHealAbility extends HealAbility

## Which creatures are healed.
@export var direction : Adjacency.Direction = Adjacency.Direction.BOTH

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "%s Heal" % Adjacency.get_text(direction)

func _get_targets_text(card: CardData, shift: Shift.Type) -> String:
	return Adjacency.get_targets_text(direction, card, shift)

## The anchor's neighbours, or every creature in `row`, the anchor included.
func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	return Adjacency.get_targets(anchor, row, direction)
