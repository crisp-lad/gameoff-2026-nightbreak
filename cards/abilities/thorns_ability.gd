## Gives this card (or, for a card attached to a creature, the creature)
## `amount` thorns: every attack on it deals that much damage back to the
## attacker, even one its armor blocks (Card.get_thorns(), Combat). Works like
## StatModifierAbility, but the thorns only ever count in the shift it triggers in
## (Thorns.counts_in_its_shift_only()): from a CREATURE or MODIFIER for that
## shift while the card stays in play, from an INSTANCE in every later shift
## of that kind.
class_name ThornsAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return Thorns.new(amount)
