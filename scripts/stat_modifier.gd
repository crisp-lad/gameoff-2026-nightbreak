## A single change to a value, such as a card's stat (held by Card) or a hand
## size (held by Hand). Abilities create a new one for each change they make,
## so each one is unique and can be removed without affecting modifiers from
## other sources.
class_name StatModifier extends RefCounted

var amount : int

func _init(p_amount: int) -> void:
	amount = p_amount
