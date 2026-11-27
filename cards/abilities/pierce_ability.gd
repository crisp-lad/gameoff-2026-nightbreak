## Lets this card (or, for a card attached to a creature, the creature) hit
## through armor in the shift it triggers in: its attacks ignore up to
## `amount` of the defender's armor (Piercing, Card.get_hit_damage(),
## Combat). Works like StatModifierAbility, so it can count (Stash, Pack),
## but the pierce only ever counts in the shift it triggers in
## (Piercing.counts_in_its_shift_only()): from a CREATURE or MODIFIER for
## that shift while the card stays in play, from an INSTANCE in every later
## shift of that kind.
class_name PierceAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return Piercing.new(amount)
