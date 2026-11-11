## Changes this card's own stat by `amount` for the shift it triggered in. If
## this card is an INSTANCE, the change is permanent instead.
## Base of every stat-changing ability. Subclasses change which cards are
## affected by overriding get_targets() and how long the change lasts by
## overriding _add_modifier(); trigger_ability() itself stays shared.
class_name StatModifierAbility extends Ability

## Amount added to the stat when this ability triggers. Use a negative value
## to reduce it.
@export var amount : int = 1

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	var row : Array[Card] = [card]
	var play_area := card.get_parent() as PlayArea
	if play_area != null:
		row = play_area.get_cards()
	for target in get_targets(card, row):
		var modifier := StatModifier.new(amount)
		_add_modifier(card, target, modifier, shift)
		# A card leaving play drops its own modifiers, so only modifiers on
		# other cards need removing when `card` leaves.
		if target != card and card.data.is_persistent():
			_on_card_leaves(card, target,
					func(current: Card) -> void: current.remove_modifier(modifier))

func get_description() -> String:
	return "%+d stat" % amount

# Changes the card's own stat, which only CREATURE cards have.
static func needs_stats() -> bool:
	return true

## By default, the card itself.
func get_targets(card: Card, _row: Array[Card]) -> Array[Card]:
	return [card]

## Adds `modifier` to `target`. By default, if the source `card` is persistent
## (CREATURE or MODIFIER), it only counts during `shift`; if it is an
## INSTANCE, it is permanent.
func _add_modifier(card: Card, target: Card, modifier: StatModifier, shift: Shift.Type) -> void:
	if card.data.is_persistent():
		target.add_shift_modifier(modifier, shift)
	else:
		target.add_modifier(modifier)
