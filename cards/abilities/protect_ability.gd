## Protects this card (or, for a card attached to a creature, the creature)
## in the shift it triggers in: every attack on it deals no damage then
## (Combat), except a big enough hit from a piercing attacker (PierceAbility).
## A persistent card's (CREATURE or MODIFIER) protection lasts for that shift
## and while the card stays in play. An INSTANCE's protects its
## creature in that shift for good, in every later shift of that kind too.
## A card is never protected in both shifts, which would make it unkillable.
## A protect does nothing for a creature that has a protection for the other
## shift, or a source of one: a face-up protect ability for the other shift
## that reaches it (get_reach()), on the creature itself, on a card attached
## to it, or, for a neighbour protect (AdjacentProtectAbility), on a creature
## of its row or a card attached to one (is_blocked()). So:
## - Protects for opposite shifts that reach one creature cancel each other
##   out, because each one re-triggers every shift and finds the other's
##   source.
## - A permanent protection (from an INSTANCE) already given for one shift
##   blocks every protect for the other: it has no source left in play to
##   cancel.
## - A card with this ability in both shifts never protects itself. Card
##   files must not do that (tests/test_card_data.gd checks them).
## The same rules tell a card whether to show a dimmed shield for the shift
## ahead (protects(), Card.shows_protection()).
## Subclasses that protect other creatures (AdjacentProtectAbility) override
## get_reach(). Like every ability that changes creatures, a protect also
## protects a creature as soon as a row change brings it into reach or
## unblocks it (Ability._affect_targets()). A protection given stays for the
## rest of the shift even if the row changes back, so a neighbour killed in
## combat can't take it away before the next hit, whatever order the hits
## resolve in.
class_name ProtectAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Protect"

func affects_creatures() -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	_give_effect(card, target, Protection.new(), shift)

## The creatures of get_reach() that protecting in `shift` wouldn't protect in
## both shifts (is_blocked()), so a dragged card doesn't highlight the others
## either.
func get_targets(anchor: Card, row: Array[Card], shift: Shift.Type) -> Array[Card]:
	var targets : Array[Card] = []
	for target in get_reach(anchor, row):
		if not is_blocked(target, row, shift):
			targets.append(target)
	return targets

## The creatures this ability protects from `anchor` in `row`, whichever
## shift and before is_blocked() rules any out: `anchor` itself by default.
## is_blocked() calls it too, so it must not depend on protections.
func get_reach(anchor: Card, _row: Array[Card]) -> Array[Card]:
	return [anchor]

## Checks `anchor`'s row as it is now (get_row()), so the shield shown for
## the shift ahead follows the row.
func protects(anchor: Card, target: Card, shift: Shift.Type) -> bool:
	return get_targets(anchor, get_row(anchor), shift).has(target)

## True if `target` has a protection for the other shift than `shift`, or a
## source of one that reaches it in `row` (see the class comment). `row` is
## the face-up creatures of `target`'s play area, as get_targets() gets it.
static func is_blocked(target: Card, row: Array[Card], shift: Shift.Type) -> bool:
	var other := Shift.opposite(shift)
	if target.is_protected(other):
		return true
	var creatures : Array[Card] = row.duplicate()
	if not creatures.has(target):
		creatures.append(target)
	for creature in creatures:
		for source in creature.get_ability_sources():
			var protect := source.get_ability(other) as ProtectAbility
			if protect != null and protect.get_reach(creature, creatures).has(target):
				return true
	return false
