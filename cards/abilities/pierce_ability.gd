## Lets this card (or, for a card attached to a creature, the creature) hit
## through protection in the shift it triggers in: an attack on a protected
## defender (ProtectAbility) deals its damage anyway when that damage, after
## the defender's armor, is more than the defender's life stat in that shift
## (Card.get_max_life(), not lowered by damage already taken). A smaller hit
## is blocked as usual (Combat.is_blocked()). It lasts like a protection: for that shift
## and while the card stays in play from a CREATURE or MODIFIER, for good in
## every later shift of that kind from an INSTANCE.
class_name PierceAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Pierce"

func affects_creatures() -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	_give_effect(card, target, Piercing.new(), shift)
