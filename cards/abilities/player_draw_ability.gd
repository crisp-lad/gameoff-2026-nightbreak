## Draws `amount` cards from the player's deck into the player's hand,
## whichever side played this card (the monster never has a hand). The card
## triggers its ability each time it enters a shift, so a persistent card
## (CREATURE or MODIFIER) draws on every shift while it stays in play, and an
## INSTANCE draws once before it resolves. It may exceed the hand size (the
## only way to: Hand.draw_card(true)); the next refill then draws nothing.
## Stops early once the deck runs out. Does nothing if there is no player
## hand.
class_name PlayerDrawAbility extends Ability

## Number of cards drawn each time this ability triggers.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "Draw " + count_text(amount, "card")

func get_explanation(_card: CardData, _shift: Shift.Type) -> String:
	return "Draws %s from your deck, even past your hand size." % count_text(amount, "card")

## It always helps the player, so it is a drawback on a monster card.
func is_drawback_for(side: Side.Type) -> bool:
	return side == Side.Type.MONSTER and amount > 0

func trigger_ability(_card: Card, _shift: Shift.Type) -> void:
	var hand := Hand.get_player_hand()
	if hand == null:
		return
	for i in amount:
		if not hand.draw_card(true):
			return
