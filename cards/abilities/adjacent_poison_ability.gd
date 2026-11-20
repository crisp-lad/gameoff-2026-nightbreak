## Damages the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row, itself included, by `amount` every time it triggers,
## like PoisonAbility does to its own card. `direction` picks the creatures
## (Adjacency). A creature played next to it in its shift is damaged at once,
## once for that trigger (Ability._affect_targets()).
class_name AdjacentPoisonAbility extends PoisonAbility

## Which creatures are damaged.
@export var direction : Adjacency.Direction = Adjacency.Direction.BOTH

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "%s Poison %d" % [Adjacency.get_text(direction), amount]

## The anchor's neighbours, or every creature in `row`, the anchor included.
func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	return Adjacency.get_targets(anchor, row, direction)
