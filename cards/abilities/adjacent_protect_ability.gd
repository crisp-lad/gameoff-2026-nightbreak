## Protects the creatures next to this one in its play area (next to the
## creature it is attached to, for a MODIFIER or an INSTANCE), or every
## creature in its row, itself included, like ProtectAbility does for its own
## card. `direction` picks the creatures (Adjacency). A creature played next
## to it in its shift is protected at once (Ability._affect_targets()). A
## protection given stays for the rest of that shift
## (for good, from an INSTANCE) even if the creature stops being its
## neighbour. Each target is blocked on its own (ProtectAbility.is_blocked()):
## one with a protect for the other shift isn't protected, the others are.
class_name AdjacentProtectAbility extends ProtectAbility

## Which creatures are protected.
@export var direction : Adjacency.Direction = Adjacency.Direction.BOTH

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "%s Protect" % Adjacency.get_text(direction)

## The anchor's neighbours, or every creature in `row`, the anchor included.
func get_reach(anchor: Card, row: Array[Card]) -> Array[Card]:
	return Adjacency.get_targets(anchor, row, direction)
