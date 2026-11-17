## Every effect (StatModifier, Armor, Protection, Piercing) on one Card, by how long it
## lasts and the shift it counts in: a modifier's stat, or the shift an armor
## or a protection blocks attacks in, or a piercing lets the card's attacks
## through protection in. An effect lasts until it is removed (add()), or is also
## removed when the card leaves the shift it was given in, its scope
## (add_scoped(), clear_scopes_except()). One that counts in both shifts is
## added for both. Card holds one and refreshes its labels after each change.
##
## Scoped effects are kept per scope, not in one "current shift" set, because
## a neighbour may add a buff for the new shift before this card has switched
## to it: switching only clears the other scopes, so that buff survives. A
## scoped modifier may count towards the other shift's stat: a buff to the
## night stat given in the day is the day's life and is gone at night.
class_name CardEffects extends RefCounted

var _permanent := EffectSet.new()
var _scoped : Dictionary[Shift.Type, EffectSet] = {
	Shift.Type.DAY: EffectSet.new(),
	Shift.Type.NIGHT: EffectSet.new(),
}
# Every set above, built once: stats and protection are read on every label
# refresh, so the queries loop over this without building any arrays.
var _all_sets : Array[EffectSet] = [_permanent, _scoped[Shift.Type.DAY], _scoped[Shift.Type.NIGHT]]

# --- Changes ---

## Adds `effect`, counting in `shift`, until it is removed.
func add(effect: RefCounted, shift: Shift.Type) -> void:
	_permanent.add(effect, shift)

## Adds `effect`, counting in `shift`, until it is removed or the card leaves
## `scope` (clear_scopes_except()).
func add_scoped(effect: RefCounted, shift: Shift.Type, scope: Shift.Type) -> void:
	_scoped[scope].add(effect, shift)

## Removes `effect` from every lifetime and shift it was added for.
func erase(effect: RefCounted) -> void:
	for effects in _all_sets:
		effects.erase(effect)

## Removes every effect.
func clear() -> void:
	for effects in _all_sets:
		effects.clear()

## Removes the effects scoped to every shift but `shift`, when the card
## switches to it.
func clear_scopes_except(shift: Shift.Type) -> void:
	for scope : Shift.Type in _scoped:
		if scope != shift:
			_scoped[scope].clear()

# --- Queries ---

## The sum of the StatModifiers counting towards `shift`'s stat.
func get_stat_change(shift: Shift.Type) -> int:
	var total := 0
	for effects in _all_sets:
		total += effects.get_stat_change(shift)
	return total

## The sum of the Armors counting in `shift`. Can be negative.
func get_armor(shift: Shift.Type) -> int:
	var total := 0
	for effects in _all_sets:
		total += effects.get_armor(shift)
	return total

## True if an effect of class `type` (e.g. Protection) counts in `shift`.
func has(type: Script, shift: Shift.Type) -> bool:
	for effects in _all_sets:
		if effects.has(type, shift):
			return true
	return false

## The effects of one lifetime, each by the shift it counts in.
class EffectSet extends RefCounted:
	var _by_shift : Dictionary[Shift.Type, Array] = {
		Shift.Type.DAY: [],
		Shift.Type.NIGHT: [],
	}

	## The sum of the StatModifiers counting towards `shift`'s stat. An Armor
	## is a StatModifier but never counts towards a stat.
	func get_stat_change(shift: Shift.Type) -> int:
		var total := 0
		for effect : RefCounted in _by_shift[shift]:
			if effect is StatModifier and effect is not Armor:
				total += (effect as StatModifier).amount
		return total

	## The sum of the Armors counting in `shift`.
	func get_armor(shift: Shift.Type) -> int:
		var total := 0
		for effect : RefCounted in _by_shift[shift]:
			var armor := effect as Armor
			if armor != null:
				total += armor.amount
		return total

	## True if an effect of class `type` counts in `shift`.
	func has(type: Script, shift: Shift.Type) -> bool:
		for effect : RefCounted in _by_shift[shift]:
			if is_instance_of(effect, type):
				return true
		return false

	func add(effect: RefCounted, shift: Shift.Type) -> void:
		_by_shift[shift].append(effect)

	## Removes `effect` from every shift it counts in.
	func erase(effect: RefCounted) -> void:
		for shift : Shift.Type in _by_shift:
			_by_shift[shift].erase(effect)

	func clear() -> void:
		for shift : Shift.Type in _by_shift:
			_by_shift[shift].clear()
