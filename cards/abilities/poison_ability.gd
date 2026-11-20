## Damages this card (or, for a card attached to a creature, the creature) by
## `amount` every time it triggers: a drawback (the Drawback family,
## docs/balancing.md). The damage adds to the card's damage taken like a hit
## does, but it isn't an attack: protection and armor don't stop it, it sets
## off no thorns and no EventBus.hit is emitted. A card it leaves with no life
## is defeated at once (poison()). Damage stays until the card leaves play,
## so a persistent card (CREATURE or MODIFIER) keeps hurting it on every
## shift it triggers in, and an INSTANCE hurts it once. Like every ability
## that changes creatures, a creature that comes into reach later in the
## shift is damaged at once, once per trigger (Ability._affect_targets()):
## that matters for AdjacentPoisonAbility.
class_name PoisonAbility extends Ability

## Damage dealt to each target every time this ability triggers.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Poison %d" % amount

func affects_creatures() -> bool:
	return true

func is_drawback_for(_side: Side.Type) -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func _affect(_card: Card, target: Card, shift: Shift.Type) -> void:
	poison(target, amount, shift)

## Deals `damage` poison damage to `target` in `shift`, past its armor and
## protection, and defeats it if that leaves it with no life: a card that
## Combat would lose is killed (Combat.is_lost_when_depleted()). The monster
## card while the monster still has face-down cards is left as it is: Combat
## heals it and reveals its cards for this damage once the next attacks on
## it are done, as for any other damage. Every poison ability deals its
## damage through here.
static func poison(target: Card, damage: int, shift: Shift.Type) -> void:
	if damage <= 0:
		return
	target.take_damage(damage)
	var play_area := target.get_play_area()
	if target.is_depleted(shift) and play_area != null and Combat.is_lost_when_depleted(play_area):
		target.kill()
