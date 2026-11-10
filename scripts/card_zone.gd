## Base class for side nodes that hold cards as child Card nodes (Hand,
## PlayArea).
class_name CardZone extends SideNode

## Returns the Card children in child order.
func get_cards() -> Array[Card]:
	var result : Array[Card] = []
	for child in get_children():
		var card := child as Card
		if card != null:
			result.append(card)
	return result
