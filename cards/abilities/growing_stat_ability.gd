## Changes this card's own stat by `amount` (from StatModifierAbility) every
## time it triggers, and the change is kept: each shift adds to the last
## instead of replacing it, so a card with this ability in both shifts gains
## `amount` on every shift. `stat` (from StatModifierAbility) picks whether
## the day stat, the night stat or both grow, whichever shift the ability
## triggered in; AUTO grows both.
## Unlike other stat abilities, a persistent card's (CREATURE or MODIFIER)
## change is not scoped to the shift it triggered in, because growing over
## shifts is the point of the ability. It still only lasts while the card is
## in play: a card leaving play drops all its modifiers, so the growth starts
## over if it is played again.
class_name GrowingStatAbility extends StatModifierAbility

func get_description(card: CardData, shift: Shift.Type) -> String:
	return "Grow " + get_amount_text(card, shift)

func is_growing() -> bool:
	return true

func _get_auto_stat(_card: CardData, _shift: Shift.Type) -> Stat:
	return Stat.BOTH

func _add_modifier(card: Card, target: CreatureStats, modifier: StatModifier, shift: Shift.Type) -> void:
	add_permanent(target, modifier, get_affected_stat(card.data, shift))
