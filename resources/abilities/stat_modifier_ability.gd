class_name StatModifierAbility extends Ability

## Amount added to the card's stat when this ability triggers. Use a negative
## value to reduce it.
@export var amount : int = 1

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_apply_to(card, card, shift)

## Adds a new modifier for `amount` to `target` and returns it so it can be
## removed later. If the source `card` is persistent (CREATURE or MODIFIER),
## the modifier only counts during `shift`; if it is an INSTANCE, it is
## permanent.
func _apply_to(card: Card, target: Card, shift: Shift.Type) -> StatModifier:
	var modifier := StatModifier.new(amount)
	if card.data.is_persistent():
		target.add_shift_modifier(modifier, shift)
	else:
		target.add_modifier(modifier)
	return modifier
