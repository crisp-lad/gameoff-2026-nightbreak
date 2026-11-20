## Grows this card's own poison (or, for a card attached to a creature, the
## creature's) by `amount` every time it triggers, then damages it by all its
## poison (Card.get_poison(), PoisonAbility.poison()): `amount` the first
## time, twice that the next, and so on. A drawback (the Drawback family,
## docs/balancing.md). The poison is kept across shifts like GrowingThornsAbility's
## thorns, and lasts while the card is in play, so it starts over if it is
## played again. Poison from every growing poison ability on a card adds up,
## so two of them hurt it faster than either alone. `stat` picks the
## shift(s) the poison counts in; AUTO grows both.
class_name GrowingPoisonAbility extends GrowingStatAbility

func get_affected_text(card: CardData, shift: Shift.Type) -> String:
	return get_shift_effect_text(get_affected_stat(card, shift), "poison")

func is_drawback_for(_side: Side.Type) -> bool:
	return true

func _create_modifier() -> StatModifier:
	return Poison.new(amount)

func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	super(card, target, shift)
	PoisonAbility.poison(target, target.get_poison(shift), shift)
