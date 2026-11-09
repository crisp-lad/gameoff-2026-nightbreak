class_name StatModifierAbility extends Ability

## Amount added to the card's stat when this ability triggers. Use a negative
## value to reduce it.
@export var amount : int = 1

func trigger_ability(card: Card) -> void:
	card.add_modifier(self)
