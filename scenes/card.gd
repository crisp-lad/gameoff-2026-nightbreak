class_name Card extends Node2D

## The card's definition. Base stats and abilities are read from here; this
## node only holds runtime state.
@export var data : CardData

var revealed := true

# Modifiers that apply in both shifts and last until removed.
var _modifiers : Array[StatModifier] = []
# Modifiers that only count towards one shift's stat. They are removed when
# the card leaves that shift. Kept per shift (not one "current" array) because
# a neighbour may add a buff for the new shift before this card has switched
# to it; switching only clears the other shift's array, so that buff survives.
var _day_modifiers : Array[StatModifier] = []
var _night_modifiers : Array[StatModifier] = []

# The shift this card's abilities were last applied for.
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY

func _ready() -> void:
	EventBus.shifted.connect(apply_shift)

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	var total := get_base_stat(shift)
	for modifier in _modifiers:
		total += modifier.amount
	for modifier in _shift_modifiers(shift):
		total += modifier.amount
	return total

## Adds a modifier that applies in both shifts until it is removed.
func add_modifier(modifier: StatModifier) -> void:
	_modifiers.append(modifier)

## Adds a modifier that only counts towards the given shift's stat and is
## removed when this card leaves that shift.
func add_shift_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	_shift_modifiers(shift).append(modifier)

func remove_modifier(modifier: StatModifier) -> void:
	_modifiers.erase(modifier)
	_day_modifiers.erase(modifier)
	_night_modifiers.erase(modifier)

func clear_modifiers() -> void:
	_modifiers.clear()
	_day_modifiers.clear()
	_night_modifiers.clear()

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: removes the modifiers of every other
## shift, then triggers this shift's ability. Does nothing if the card is
## already in this shift, so modifiers never stack. A non-persistent card
## (INSTANCE) in play then resolves: it leaves play and is freed.
func apply_shift(shift: Shift.Type) -> void:
	if _has_active_shift and _active_shift == shift:
		return
	for other : Shift.Type in Shift.Type.values():
		if other != shift:
			_shift_modifiers(other).clear()
	_has_active_shift = true
	_active_shift = shift

	var ability := get_ability(shift)
	if ability != null:
		ability.trigger_ability(self, shift)
	if data != null and not data.is_persistent() and get_parent() is PlayArea:
		_leave_play()

## Removes all shift modifiers and clears the active shift, so the next
## apply_shift() call triggers its ability again.
func reset_shift() -> void:
	_day_modifiers.clear()
	_night_modifiers.clear()
	_has_active_shift = false

## Removes the card from its play area right away, not just queue_free():
## other cards may trigger later in the same shift and must not see it as a
## neighbour.
func _leave_play() -> void:
	get_parent().remove_child(self)
	queue_free()

func _shift_modifiers(shift: Shift.Type) -> Array[StatModifier]:
	return _day_modifiers if shift == Shift.Type.DAY else _night_modifiers
