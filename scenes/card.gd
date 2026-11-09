class_name Card extends Node2D

## The card's definition. Base stats and abilities are read from here; this
## node only holds runtime state.
@export var data : CardData

var revealed := true

# Modifiers that apply in both shifts (added outside a shift ability).
var _modifiers : Array[StatModifierAbility] = []

# The shift this card's stats are currently applied for.
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY
# Modifiers added by the active shift's ability. They only count towards the
# active shift's stat and are removed when the shift changes.
var _shift_modifiers : Array[StatModifierAbility] = []

func _ready() -> void:
	EventBus.shifted_day.connect(apply_shift.bind(Shift.Type.DAY))
	EventBus.shifted_night.connect(apply_shift.bind(Shift.Type.NIGHT))

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	var total := get_base_stat(shift)
	for modifier in _modifiers:
		total += modifier.amount
	if _has_active_shift and shift == _active_shift:
		for modifier in _shift_modifiers:
			total += modifier.amount
	return total

func add_modifier(modifier: StatModifierAbility) -> void:
	_modifiers.append(modifier)

func remove_modifier(modifier: StatModifierAbility) -> void:
	_modifiers.erase(modifier)
	_shift_modifiers.erase(modifier)

func clear_modifiers() -> void:
	_modifiers.clear()
	_shift_modifiers.clear()

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: reverts the modifiers added by the
## previous shift's ability, then triggers this shift's ability. Does nothing
## if the card is already in this shift, so modifiers never stack.
func apply_shift(shift: Shift.Type) -> void:
	if _has_active_shift and _active_shift == shift:
		return
	_revert_shift_modifiers()
	_has_active_shift = true
	_active_shift = shift

	var ability := get_ability(shift)
	if ability == null:
		return
	# Any modifier the ability adds belongs to this shift and is reverted later.
	var count_before := _modifiers.size()
	ability.trigger_ability(self)
	_shift_modifiers = _modifiers.slice(count_before)
	_modifiers.resize(count_before)

## Removes the active shift's modifiers and clears the active shift, so the
## next apply_shift() call triggers its ability again.
func reset_shift() -> void:
	_revert_shift_modifiers()
	_has_active_shift = false

func _revert_shift_modifiers() -> void:
	_shift_modifiers.clear()
