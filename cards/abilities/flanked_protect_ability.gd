## Protects like ProtectAbility, but only while this card (or, for a card
## attached to a creature, the creature) has a face-up creature on both its
## left and its right in its play area. It checks when it triggers (on
## entering play and each time its shift starts) and, in its active shift,
## each time the row changes (ProtectAbility.on_row_changed()). A creature
## played into the row goes at its right end, so a creature with this ability
## is never flanked as it is played, but is protected as soon as a creature is
## played to its right. A protection given stays for the rest of that shift
## (for good, from an INSTANCE) even if a neighbour leaves play.
class_name FlankedProtectAbility extends ProtectAbility

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Protect if flanked"

func _condition_met(anchor: Card, row: Array[Card]) -> bool:
	var index := row.find(anchor)
	return index > 0 and index < row.size() - 1
