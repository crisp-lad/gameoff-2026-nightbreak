## Changes the stat of the creatures next to this one in its play area (next
## to the creature it is attached to, for a MODIFIER or an INSTANCE) instead
## of its own, or of every creature in its row, its own included. Uses
## `amount` and `stat` from StatModifierAbility. If this card is persistent
## (CREATURE or MODIFIER), the modifier only lasts for the shift and while
## this card stays in play: it is removed from the targets when this card
## leaves. A creature played next to it in its shift gets the modifier at
## once (Ability._affect_targets()). If it is an INSTANCE, the modifier is
## permanent.
class_name AdjacentStatModifierAbility extends StatModifierAbility

## Which creatures the modifier is applied to.
@export var direction : Adjacency.Direction = Adjacency.Direction.BOTH

func get_description(card: CardData, shift: Shift.Type) -> String:
	return "%s %s" % [Adjacency.get_text(direction), get_amount_text(card, shift)]

func _get_targets_text(card: CardData, shift: Shift.Type) -> String:
	return Adjacency.get_targets_text(direction, card, shift)

func _get_hits_text(card: CardData, shift: Shift.Type) -> String:
	return "the hits of " + _get_targets_text(card, shift)

## The anchor's neighbours, or every creature in `row`, the anchor included.
func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	return Adjacency.get_targets(anchor, row, direction)
