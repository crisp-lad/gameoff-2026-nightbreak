## Shifts the game to the other shift when it triggers: day to night or night
## to day. The new shift is announced once every card has reacted to the
## shift this ability triggered in. If the game has already left that shift
## (another shift ability triggered first in the same shift), this does
## nothing, so two shift cards don't cancel out or shift day to day. Only one shift can be chained off a shift change
## (ShiftToken.shift_to()), so a card can't undo the shift another card just
## made, and two cards shifting opposite ways don't loop. The
## change of shift is not undone when the card leaves play, so the card's
## type doesn't change how long it lasts. Does nothing if there is no shift
## token.
class_name ShiftAbility extends Ability

## "Bring night" in the day slot, "Bring day" in the night slot: it only
## shifts from the shift it triggers in to the other one.
func get_description(_card: CardData, shift: Shift.Type) -> String:
	return "Bring night" if shift == Shift.Type.DAY else "Bring day"

func trigger_ability(_card: Card, shift: Shift.Type) -> void:
	var token := ShiftToken.get_shift_token()
	if token == null or token.shift_type != shift:
		return
	token.shift_to(Shift.opposite(shift))
