## Shifts the game to the other shift when it triggers: day to night or night
## to day. The new shift is announced once every card has reacted to the
## shift this ability triggered in. If the game has already left that shift
## (another shift ability triggered first in the same shift), this does
## nothing, so two shift cards don't cancel out or shift day to day. A card's
## shift is final (ShiftToken.shift_to()): no other card can shift back
## off it, so a card played or revealed with a shift does what it says, and a
## card shifting back off the round's shift can't be undone either; two cards
## shifting opposite ways don't loop. Where it can't shift it does nothing,
## and doesn't count as acting (would_act()), so its card isn't shown
## triggering. The change of shift is not undone when the card leaves play,
## so the card's type doesn't change how long it lasts. Does nothing if there
## is no shift token.
class_name ShiftAbility extends Ability

## "Bring night" in the day slot, "Bring day" in the night slot: it only
## shifts from the shift it triggers in to the other one.
func get_description(_card: CardData, shift: Shift.Type) -> String:
	return "Bring night" if shift == Shift.Type.DAY else "Bring day"

func get_explanation(_card: CardData, shift: Shift.Type) -> String:
	return "Shifts to %s immediately." % ("night" if shift == Shift.Type.DAY else "day")

## Only while the shift token can still shift away from `shift`
## (ShiftToken.can_shift_from()).
func would_act(_card: Card, shift: Shift.Type) -> bool:
	var token := ShiftToken.get_shift_token()
	return token != null and token.can_shift_from(shift)

func trigger_ability(card: Card, shift: Shift.Type) -> void:
	if would_act(card, shift):
		ShiftToken.get_shift_token().shift_to(Shift.opposite(shift), true)
