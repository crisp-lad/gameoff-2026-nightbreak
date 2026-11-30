## A single change to a value, such as a card's stat (held by Card) or a hand
## size (held by Hand). Abilities create a new one for each change they make,
## so each one is unique and can be removed without affecting modifiers from
## other sources.
class_name StatModifier extends RefCounted

var amount : int

func _init(p_amount: int) -> void:
	amount = p_amount

## A new modifier of the same class for `p_amount`, e.g. to recount a copy's
## Pack amount (CardEffects.recount()). OnHit overrides it to keep its status.
func with_amount(p_amount: int) -> StatModifier:
	var script : GDScript = get_script()
	return script.new(p_amount) as StatModifier

## Names what this modifier changes, for descriptions
## (StatModifierAbility.get_amount_text()): "" for a stat change, which a
## description names by its stat's icon instead. Thorns, OnHit and
## Piercing override it.
func get_effect_name() -> String:
	return ""

## The icon token (AbilityText.TOKEN_ICONS) a description draws before
## get_effect_name() (StatModifierAbility.get_amount_text()): "" for none.
## Thorns, OnHit and Piercing override it.
func get_token() -> String:
	return ""

## True for a modifier that counts only in the shift its ability triggered
## in, whatever the ability's `stat`, card type or Grow
## (StatModifierAbility.get_affected_stat()): Thorns, OnHit and Piercing.
## Their descriptions needn't name another shift.
func counts_in_its_shift_only() -> bool:
	return false

## True for a modifier that always counts in both shifts, whatever the
## ability's `stat` or card type (StatModifierAbility.get_affected_stat()):
## Life, since life is the same in both shifts.
func counts_in_both_shifts() -> bool:
	return false

## True for a modifier that may only add: its ability refuses a negative
## amount and a count (StatModifierAbility.amount, count), whose recount
## changes the amount in place and could lower it. Life, whose loss removes
## damage only when the modifier itself goes (CreatureStats).
func is_gain_only() -> bool:
	return false
