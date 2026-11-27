## When one Card's abilities trigger, and what they keep doing while they
## last: the shift they were last applied for (its active shift), the row
## reactions of the ability triggered for it, and whether a non-persistent
## card (INSTANCE) is resolving or, if it stays when resolved
## (Card.stays_when_resolved), used up. Card holds one and calls it from its
## public methods (Card.apply_shift() and the ones after it); it reads only
## the card's public state. A RefCounted, not a node: it needs no scene tree.
class_name CardTrigger extends RefCounted

## Emitted when the card resolves and stays in play, used up (is_used_up()),
## so the card can redraw its face greyed out.
signal used_up

var _card : Card
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY
# True while a non-persistent card (INSTANCE) is triggering its ability, before
# it resolves (trigger()).
var _resolving := false
# True once a card that stays when resolved has resolved: it never triggers
# again.
var _used_up := false
# What the ability triggered for the active shift does when the row changes
# (react_to_row(), on_row_changed()). Cleared when the next shift is applied
# and when the card leaves play.
var _row_reactions : Array[Ability.RowReaction] = []

func _init(card: Card) -> void:
	_card = card

# --- Triggering ---

## True if the card's ability can trigger for `shift`: not while it resolves,
## once it is used up, or if `shift` is already its active shift, so modifiers
## never stack.
func can_trigger(shift: Shift.Type) -> bool:
	return not _resolving and not _used_up \
			and not (_has_active_shift and _active_shift == shift)

## Switches the card's active shift to `shift` and triggers that shift's
## ability; check can_trigger() first. A non-persistent card (INSTANCE) in
## play then resolves: it is discarded, or if it stays when resolved it stays
## where it is, used up, and never triggers again. It triggers only once:
## while its ability runs it ignores further shifts. Otherwise an INSTANCE
## that shifts (ShiftAbility) would react to its own shift, which is
## announced before it is discarded, and its other shift's ability would
## shift straight back. Returns true if an ability triggered and acted
## (Ability.would_act()). An ability that acts is logged first, with its
## text (EventBus.logged), so the lines of what it does follow it.
func trigger(shift: Shift.Type) -> bool:
	_row_reactions.clear()
	if _has_active_shift:
		_card.trigger_ended.emit()
	_has_active_shift = true
	_active_shift = shift
	# After the active shift changes, which decides which stat shows as armor.
	_card.queue_labels()

	var resolves := _card.data != null and not _card.data.is_persistent()
	var ability := _card.get_ability(shift)
	# Before it triggers, which may change what it would do (a shift).
	var acts := ability != null and ability.would_act(_card, shift)
	if acts:
		EventBus.logged.emit("%s's %s ability: %s" % [CombatLog.name_of(_card), Shift.Type.keys()[shift],
				AbilityText.to_plain(ability.get_description(_card.data, shift))])
	if ability != null:
		_resolving = resolves
		ability.trigger_ability(_card, shift)
		_resolving = false
	if resolves and _card.is_in_play():
		if _card.stays_when_resolved:
			_used_up = true
			used_up.emit()
		else:
			_card.discard()
	return acts

## Ends the trigger when the card leaves play: emits Card.trigger_ended if it
## had an active shift, and forgets the shift and its row reactions, so it
## triggers again if played again.
func leave_play() -> void:
	if _has_active_shift:
		_card.trigger_ended.emit()
	_has_active_shift = false
	_row_reactions.clear()

## Takes `other`'s active shift, for a copy of its card (Card.create_copy()).
func copy_active_shift(other: CardTrigger) -> void:
	_has_active_shift = other._has_active_shift
	_active_shift = other._active_shift

# --- Row reactions ---

## Calls `reaction` each time the card's play area's row changes
## (on_row_changed()), until the next shift is applied to the card or it
## leaves play.
func react_to_row(reaction: Ability.RowReaction) -> void:
	_row_reactions.append(reaction)

## The row reactions of the ability triggered for the active shift
## (react_to_row()), for a combat forecast to preview.
func get_row_reactions() -> Array[Ability.RowReaction]:
	return _row_reactions.duplicate()

## Runs the row reactions after a change in the card's row. Does nothing
## while a non-persistent card resolves, or while a shift is being applied
## and the card hasn't switched to the shift token's new shift yet.
func on_row_changed() -> void:
	if not _has_active_shift or _resolving:
		return
	var token := ShiftToken.get_shift_token()
	if token != null and token.shift_type != _active_shift:
		return
	for reaction in _row_reactions.duplicate():
		reaction.run()

# --- State ---

## True if the card's abilities were applied for a shift (trigger()) since it
## entered play.
func has_active_shift() -> bool:
	return _has_active_shift

## True once the card has resolved and stayed in play: it never triggers
## again.
func is_used_up() -> bool:
	return _used_up

## True if the card's ability for `shift` won't trigger: a card in play
## triggers for its active shift, any other card for the shift token's current
## shift once it is played (unless Card.shows_current_shift is off). Nothing
## is inactive without either. A used-up card has no shift left to trigger
## for, so both are inactive.
func is_inactive_shift(shift: Shift.Type) -> bool:
	if _used_up:
		return true
	if _has_active_shift:
		return shift != _active_shift
	if not _card.shows_current_shift:
		return false
	var token := ShiftToken.get_shift_token()
	return token != null and shift != token.shift_type
