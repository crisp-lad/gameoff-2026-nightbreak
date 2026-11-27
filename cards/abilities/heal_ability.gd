## Heals this card (or, for a card attached to a creature, the creature) to
## full life when it triggers: removes all the damage it has taken
## (Card.heal()), which otherwise stays until it leaves play (Combat). On the
## monster card that delays its next reveal, which only a full life's worth
## of damage brings. It heals once per trigger: from a CREATURE or MODIFIER
## each time its shift comes, from an INSTANCE once, when it resolves. Like
## every ability that changes creatures it also reaches creatures that come
## into reach later in the shift (Ability._affect_targets()): a creature
## entering play has no damage yet, but a damaged one that comes next to a
## neighbour heal when the creature between them dies is healed before
## combat checks its life (Combat). A heal is never undone, so the
## card's type only changes how often it heals. A monster card's heal on an
## INSTANCE does nothing: the monster card has just healed to reveal it
## (Combat).
class_name HealAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Heal"

func get_explanation(card: CardData, shift: Shift.Type) -> String:
	return "Heals %s back to full life." % _get_targets_text(card, shift)

func affects_creatures() -> bool:
	return true

## Only while one of its targets has damage to heal, so its card isn't shown
## triggering for nothing.
func would_act(card: Card, shift: Shift.Type) -> bool:
	var anchor := card.get_ability_anchor()
	return get_targets(anchor, get_row(anchor), shift).any(
			func(target: Card) -> bool: return target.damage_taken > 0)

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

## Heals `target` if it has damage, and logs how much (EventBus.logged).
# Logs the heal, then heals (_give_effects()).
func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	if target.damage_taken <= 0:
		return
	EventBus.logged.emit("%s heals %d damage" % [CombatLog.name_of(target), target.damage_taken])
	give_effects(card, target.stats, shift)

# Heals all of `target`'s damage. It gives no effect, so nothing goes when the
# card leaves play.
func _give_effects(_card: Card, target: CreatureStats, _shift: Shift.Type,
		_creatures: int) -> Array[RefCounted]:
	target.heal()
	return []
