## Changes this card's own stat by `amount` for the shift it triggered in. If
## this card is an INSTANCE, the change is permanent instead.
## Base of every stat-changing ability. Subclasses change which cards are
## affected by overriding _get_targets() and how long the change lasts by
## overriding _add_modifier(); trigger_ability() itself stays shared.
class_name StatModifierAbility extends Ability

## Amount added to the stat when this ability triggers. Use a negative value
## to reduce it.
@export var amount : int = 1

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	for target in _get_targets(card):
		var modifier := StatModifier.new(amount)
		_add_modifier(card, target, modifier, shift)
		# A card leaving play drops its own modifiers, so only modifiers on
		# other cards need removing when `card` leaves.
		if target != card and card.data.is_persistent():
			_remove_when_card_leaves(card, target, modifier)

func get_description() -> String:
	return "%+d stat" % amount

# Changes the card's own stat, which only CREATURE cards have.
static func needs_stats() -> bool:
	return true

## Returns the cards whose stat this ability changes. By default, the card
## itself.
func _get_targets(card: Card) -> Array[Card]:
	return [card]

## Adds `modifier` to `target`. By default, if the source `card` is persistent
## (CREATURE or MODIFIER), it only counts during `shift`; if it is an
## INSTANCE, it is permanent.
func _add_modifier(card: Card, target: Card, modifier: StatModifier, shift: Shift.Type) -> void:
	if card.data.is_persistent():
		target.add_shift_modifier(modifier, shift)
	else:
		target.add_modifier(modifier)

# Removes `modifier` from `target` when `card` leaves play. This ability
# resource is shared between cards, so the signal connection holds the
# per-card state. A lambda is used instead of bind(): callables that differ
# only in their bound arguments count as the same connection, so a second
# trigger on the same target (e.g. in the next shift) would fail to connect.
# Removing twice is harmless. `target` is held as a WeakRef because Godot logs
# an error when a lambda runs after one of its captured objects was freed.
static func _remove_when_card_leaves(card: Card, target: Card, modifier: StatModifier) -> void:
	var target_ref : WeakRef = weakref(target)
	var remove := func() -> void:
		var current := target_ref.get_ref() as Card
		if current != null:
			current.remove_modifier(modifier)
	card.tree_exiting.connect(remove, CONNECT_ONE_SHOT)
