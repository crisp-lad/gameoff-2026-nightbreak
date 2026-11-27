## Changes the player's hand size by `amount`, whichever side played this
## card (the monster never has a hand). Use a negative value to reduce it. If
## this card is persistent (CREATURE or MODIFIER), the change only lasts for
## the shift and while this card stays in play. If it is an INSTANCE, the
## change is permanent. Does nothing if there is no player hand.
class_name PlayerHandSizeAbility extends Ability

## Amount added to the hand size. Use a negative value to reduce it.
@export var amount : int = 1

func get_description(_card: CardData, _shift: Shift.Type) -> String:
	return "%+d hand size" % amount

## "Your hand draws up to 1 more card each turn during the day."
func get_explanation(card: CardData, shift: Shift.Type) -> String:
	var more := "more" if amount >= 0 else "fewer"
	return "Your hand draws up to %d %s %s each turn %s." % [absi(amount), more,
			"card" if absi(amount) == 1 else "cards", get_lasting_text(card, shift)]

## A bigger hand helps the player, so it is a drawback on a monster card. A
## smaller one is not one on a player card: it costs nothing measurable, since
## the deck then lasts longer (docs/balancing.md, Pool targets).
func is_drawback_for(side: Side.Type) -> bool:
	return side == Side.Type.MONSTER and amount > 0

func trigger_ability(card: Card, _shift: Shift.Type) -> void:
	var hand := Hand.get_player_hand()
	if hand == null:
		return
	var modifier := StatModifier.new(amount)
	hand.add_size_modifier(modifier)
	if not card.data.is_persistent():
		return
	# Removing twice (on leaving play and at the next shift) is harmless.
	var remove := _on_card_leaves(card, hand,
			func(current: Hand) -> void: current.remove_size_modifier(modifier))
	# Connections made while `shifted` is being emitted are not called until
	# the next shift.
	EventBus.shifted.connect(remove.unbind(1), CONNECT_ONE_SHOT)
