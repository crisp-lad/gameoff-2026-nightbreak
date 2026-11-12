## Discards `amount` random cards from the player's hand into the player's
## discard pile, whichever side played this card (the monster never has a
## hand). The card triggers its ability each time it enters a shift, so a
## persistent card (CREATURE or MODIFIER) discards on every shift while it
## stays in play, and an INSTANCE discards once before it resolves. Stops
## early once the hand is empty. Does nothing if there is no player hand.
class_name PlayerDiscardAbility extends Ability

## Number of cards discarded each time this ability triggers.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Discard %s at random" % count_text(amount, "card")

func trigger_ability(_card: Card, _shift: Shift.Type) -> void:
	var hand := Hand.get_player_hand()
	if hand == null:
		return
	for i in amount:
		var cards := hand.get_cards()
		if cards.is_empty():
			return
		(cards.pick_random() as Card).discard()
