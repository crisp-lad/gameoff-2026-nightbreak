## A single change to a card's stat, held by Card at runtime. Abilities create
## a new one for each card they modify, so each one is unique and can be
## removed without affecting modifiers from other sources.
class_name StatModifier extends RefCounted

var amount : int

func _init(p_amount: int) -> void:
	amount = p_amount
