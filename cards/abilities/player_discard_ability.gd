## Discards `amount` random cards from the player's hand into the player's
## discard pile, whichever side played this card (the monster never has a
## hand). The card triggers its ability each time it enters a shift, so a
## persistent card (CREATURE or MODIFIER) discards on every shift while it
## stays in play, and an INSTANCE discards once before it resolves
## (Hand.discard_random()). Does nothing if there is no player hand.
class_name PlayerDiscardAbility extends Ability

## Number of cards discarded each time this ability triggers.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Discard %d random" % amount

func get_explanation(_card: CardData, _shift: Shift.Type) -> String:
	return "Discards %s from your hand, picked at random." % count_text(amount, "card")

## It always hurts the player, so it is a drawback on a player card.
func is_drawback_for(side: Side.Type) -> bool:
	return side == Side.Type.PLAYER

func trigger_ability(_card: Card, _shift: Shift.Type) -> void:
	var hand := Hand.get_player_hand()
	if hand != null:
		hand.discard_random(amount)
