## Lets this card (or, for a card attached to a creature, the creature) hit
## through armor in the shift it triggers in: its attacks ignore the
## defender's armor (Card.get_armor()) (Card.get_hit_damage(), Combat). It lasts for that shift and while the card
## stays in play from a CREATURE or MODIFIER, for good in every later shift of
## that kind from an INSTANCE.
class_name PierceAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Pierce"

func get_explanation(card: CardData, shift: Shift.Type) -> String:
	var owner := get_anchor_text(card, shift, "its")
	return "%s%s attacks ignore the target's armor %s." % [owner[0].to_upper(), owner.substr(1),
			get_lasting_text(card, shift, true)]

func affects_creatures() -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func _give_effects(card: Card, target: CreatureStats, shift: Shift.Type,
		_creatures: int) -> Array[RefCounted]:
	return _give_effect(card, target, Piercing.new(), shift)
