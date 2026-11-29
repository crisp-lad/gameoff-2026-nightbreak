## Kills one random face-up creature in its card's row, the way combat kills
## it (Card.kill()): it is discarded with the cards attached to it. It never
## kills the card's own anchor (Card.get_ability_anchor()): a creature never
## kills itself, and a card played on a creature never kills that creature.
## It is a player drawback (the Drawback family, docs/balancing.md), so a
## monster never has it (is_for_monsters()).
## The card triggers its ability each time it enters a shift, so a persistent
## card (CREATURE or MODIFIER) kills on every shift while it stays in play,
## and an INSTANCE kills once before it resolves. It acts once, at the
## trigger, rather than through _affect_targets(): a creature played later in
## the shift is safe. Does nothing if there is no other creature to kill.
class_name PlayerKillAbility extends Ability

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Kill 1 random"

## Names the creature it spares, if any: a card that isn't a creature and
## isn't played on one (an INSTANCE's kill) spares none.
func get_explanation(card: CardData, shift: Shift.Type) -> String:
	if card.type != CardData.Type.CREATURE and not card.is_played_on_creature(shift):
		return "Kills a random creature in your row."
	return "Kills a random creature in your row other than %s." % get_anchor_text(card, shift, "itself")

func is_for_monsters() -> bool:
	return false

func is_drawback_for(side: Side.Type) -> bool:
	return side == Side.Type.PLAYER

## Kills one of get_targets(), so they are the creatures it acts on.
func acts_on_creatures() -> bool:
	return true

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	var anchor := card.get_ability_anchor()
	var targets := get_targets(anchor, get_row(anchor), shift)
	if not targets.is_empty():
		(targets.pick_random() as Card).kill()

## The creatures that may be killed: every creature in `row` but `anchor`. A
## dragged card highlights them all, since which one dies is random.
func get_targets(anchor: Card, row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	return row.filter(func(creature: Card) -> bool: return creature != anchor)
