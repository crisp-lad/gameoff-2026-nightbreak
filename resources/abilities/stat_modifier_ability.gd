class_name StatModifierAbility extends Ability

## Amount added to the card's stat when this ability triggers. Use a negative
## value to reduce it.
@export var amount : int = 1
## If true, the modifier only counts during the shift it was triggered in and
## is removed when the shift changes. If false, it lasts until removed.
@export var lasts_until_shift_change := true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	if lasts_until_shift_change:
		card.add_shift_modifier(self, shift)
	else:
		card.add_modifier(self)
