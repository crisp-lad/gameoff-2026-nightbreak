## Protects this card (or, for a card attached to a creature, the creature)
## in the shift it triggers in: every attack on it deals no damage then
## (Combat), except a big enough hit from a piercing attacker (PierceAbility).
## A persistent card's (CREATURE or MODIFIER) protection lasts for that shift
## and while the card stays in play. An INSTANCE's protects its
## creature in that shift for good, in every later shift of that kind too.
## A card is never protected in both shifts, which would make it unkillable.
## A protect does nothing while its creature has a protection for the other
## shift, or a source of one: a face-up protect ability for the other shift
## on the creature itself or on a card attached to it. So:
## - Protects for opposite shifts on one creature cancel each other out,
##   because each one re-triggers every shift and finds the other's source.
## - A permanent protection (from an INSTANCE) already given for one shift
##   blocks every protect for the other: it has no source left in play to
##   cancel.
## - A card with this ability in both shifts never protects. Card files must
##   not do that (tests/test_card_data.gd checks them).
## The same rules tell the card whether to show a dimmed shield for the shift
## ahead (protects(), Card.shows_protection()).
## Subclasses that only protect in some positions in the row (e.g.
## FlankedProtectAbility) override _condition_met(). Besides on triggering,
## they protect as soon as a row change meets it (on_row_changed()). They
## still count as a
## source of protection for is_blocked() wherever they are, so whether two
## protects cancel never depends on where the creature is.
class_name ProtectAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Protect"

func affects_creatures() -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	var anchor := card.get_ability_anchor()
	for target in get_targets(anchor, get_row(anchor), shift):
		_give_effect(card, target, Protection.new(), shift)

## Protects at once when the row changes so that the anchor's place now meets
## _condition_met() (e.g. a creature played to the right of a
## FlankedProtectAbility), instead of waiting for the shift to come back.
## Only adds: a protection already given stays for the rest of the shift
## even if the row changes back, so a neighbour killed in combat can't take
## it away before the next hit, whatever order the hits resolve in. Skipped
## while the anchor is already protected in `shift`, so row changes don't
## stack protections. (If that other protection's source then leaves play,
## this one only protects again at the next row change or trigger.)
func on_row_changed(card: Card, shift: Shift.Type) -> void:
	if not card.get_ability_anchor().is_protected(shift):
		trigger_ability(card, shift)

## `anchor`, unless protecting it in `shift` would protect it in both shifts
## (is_blocked()) or its place in `row` doesn't meet _condition_met(): then
## none, so a dragged card doesn't highlight it either.
func get_targets(anchor: Card, row: Array[Card], shift: Shift.Type) -> Array[Card]:
	if is_blocked(anchor, shift) or not _condition_met(anchor, row):
		return []
	return [anchor]

## Checks `anchor`'s row as it is now (get_row()), so the shield shown for
## the shift ahead follows the row.
func protects(anchor: Card, shift: Shift.Type) -> bool:
	return not get_targets(anchor, get_row(anchor), shift).is_empty()

## True if `anchor`'s place in `row` lets it be protected. Always, by default.
func _condition_met(_anchor: Card, _row: Array[Card]) -> bool:
	return true

## True if `target` has a protection for the other shift than `shift`, or a
## source of one (see the class comment).
static func is_blocked(target: Card, shift: Shift.Type) -> bool:
	var other := Shift.opposite(shift)
	if target.is_protected(other):
		return true
	for source in target.get_ability_sources():
		if source.get_ability(other) is ProtectAbility:
			return true
	return false
