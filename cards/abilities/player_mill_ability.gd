## Moves the top `amount` cards of the player's deck onto the player's
## discard pile, whichever side played this card (the monster never has a
## deck). The deck never reshuffles and the player loses on a turn that starts
## with an empty hand, so this shortens the game. The card triggers its
## ability each time it enters a shift, so a persistent card (CREATURE or
## MODIFIER) mills on every shift while it stays in play, and an INSTANCE
## mills once before it resolves. Stops early once the deck is empty. Does
## nothing if there is no player deck.
class_name PlayerMillAbility extends Ability

## Number of cards milled each time this ability triggers.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Mill %d" % amount

## "Discards the top card of your deck." for 1, "the top 3 cards" for more.
func get_explanation(_card: CardData, _shift: Shift.Type) -> String:
	return "Discards the top %s of your deck." % ("card" if amount == 1 else count_text(amount, "card"))

## It always hurts the player, so it is a drawback on a player card.
func is_drawback_for(side: Side.Type) -> bool:
	return side == Side.Type.PLAYER

func trigger_ability(_card: Card, _shift: Shift.Type) -> void:
	var deck := Deck.get_for_side(Side.Type.PLAYER)
	if deck == null:
		return
	var pile := DiscardPile.get_for_side(Side.Type.PLAYER)
	for i in amount:
		var data := deck.take_top()
		if data == null:
			return
		if pile != null:
			# Flies the card face up from the deck, so the player sees what
			# was lost.
			pile.discard(Card.create(data), deck.get_global_card_position())
