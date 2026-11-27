## Gives this card (or, for a card attached to a creature, the creature)
## `amount` more full life (Life, CreatureStats.get_max_life()). Works like
## StatModifierAbility, but life is the same in both shifts, so the gain
## counts in both (Life.counts_in_both_shifts()): from a CREATURE or MODIFIER
## for the shift it triggered in, while the card stays in play; from an
## INSTANCE for good. When the gain goes, it takes as much damage with it, so
## it never kills (CreatureStats). It only adds: no negative amount, no Stash
## or Pack (Life.is_gain_only()), and no Grow version.
class_name LifeAbility extends StatModifierAbility

func _create_modifier() -> StatModifier:
	return Life.new(amount)
