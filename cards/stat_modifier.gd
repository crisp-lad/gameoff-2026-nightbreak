## A single change to a value, such as a card's stat (held by Card) or a hand
## size (held by Hand). Abilities create a new one for each change they make,
## so each one is unique and can be removed without affecting modifiers from
## other sources.
class_name StatModifier extends RefCounted

var amount : int

func _init(p_amount: int) -> void:
	amount = p_amount

## Names what this modifier changes, for descriptions
## (StatModifierAbility.get_amount_text()): "" for a stat change, which a
## description names by its stat's icon instead. Armor, Thorns and OnHit
## override it.
func get_effect_name() -> String:
	return ""

## True for a modifier that counts only in the shift its ability triggered
## in, whatever the ability's `stat`, card type or Grow
## (StatModifierAbility.get_affected_stat()): Thorns and OnHit. Their
## descriptions needn't name another shift.
func counts_in_its_shift_only() -> bool:
	return false
