## Protects like ProtectAbility, but only while this card (or, for a card
## attached to a creature, the creature) has a face-up creature on both its
## left and its right in its play area. Like every protect, it checks when it
## triggers: on entering play and each time its shift starts. A protection
## given then stays for the rest of that shift (for good, from an INSTANCE)
## even if a neighbour leaves play. A creature played into the row goes at its
## right end, so a creature with this ability is never flanked on the turn it
## is played: it needs a creature played after it before its shift comes back.
class_name FlankedProtectAbility extends ProtectAbility

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Block all attacks if between 2 creatures"

func _condition_met(anchor: Card, row: Array[Card]) -> bool:
	var index := row.find(anchor)
	return index > 0 and index < row.size() - 1
