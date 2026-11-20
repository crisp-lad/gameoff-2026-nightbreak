## Grows the poison of the creatures next to this one in its play area (or of
## every creature in its row, itself included) by `amount` every time it
## triggers, then damages each by all its poison, like GrowingPoisonAbility
## does to its own card. `direction` picks the creatures and `stat` the
## shift(s) the poison counts in; AUTO grows both. If this card is persistent
## (CREATURE or MODIFIER), the poison is removed from them when this card
## leaves play (the damage stays). If it is an INSTANCE, it is permanent.
class_name AdjacentGrowingPoisonAbility extends AdjacentGrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "poison")

func is_drawback_for(_side: Side.Type) -> bool:
	return true

func _create_modifier() -> StatModifier:
	return Poison.new(amount)

func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	super(card, target, shift)
	PoisonAbility.poison(target, target.get_poison(shift), shift)
