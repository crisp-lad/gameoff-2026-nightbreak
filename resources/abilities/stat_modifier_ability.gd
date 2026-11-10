class_name StatModifierAbility extends Ability

## Amount added to the card's stat when this ability triggers. Use a negative
## value to reduce it.
@export var amount : int = 1
## If true, the modifier only counts during the shift it was triggered in and
## is removed when the shift changes. If false, it lasts until removed.
@export var lasts_until_shift_change := true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_apply_to(card, shift)

## Adds a new modifier for `amount` to `target`, scoped by
## `lasts_until_shift_change`, and returns it so it can be removed later.
func _apply_to(target: Card, shift: Shift.Type) -> StatModifier:
	var modifier := StatModifier.new(amount)
	if lasts_until_shift_change:
		target.add_shift_modifier(modifier, shift)
	else:
		target.add_modifier(modifier)
	return modifier
