## Every effect (StatModifier, Thorns, OnHit, Poison, Brittle, Frail,
## Piercing) on one Card, by how long it lasts and the shift it counts in: a
## modifier's stat, or the shift thorns hit back in, an on-hit gives statuses in, a Brittle or Frail lowers armor or damage
## in, or a piercing lets the card's attacks ignore armor in. Poison counts in
## both. An effect lasts until it is removed (add()), or is also
## removed when the card leaves the shift it was given in, its scope
## (add_scoped(), clear_scopes_except()). One that counts in both shifts is
## added for both. Card holds one and refreshes its labels after each change.
##
## Scoped effects are kept per scope, not in one "current shift" set, because
## a neighbour may add a buff for the new shift before this card has switched
## to it: switching only clears the other scopes, so that buff survives. A
## scoped modifier may count towards the other shift's stat: a buff to the
## night stat given in the day is the day's armor and is gone at night.
##
## Two notes on effects are kept with them, so a copy (copy()) can follow
## the rules a combat forecast needs without the card's signals: the card
## that gave an effect it loses when that card leaves play (set_source(),
## erase_from()), and the amount per player creature of a Pack effect,
## recounted when creatures die (set_per_creature(), recount()).
class_name CardEffects extends RefCounted

var _permanent := EffectSet.new()
var _scoped : Dictionary[Shift.Type, EffectSet] = {
	Shift.Type.DAY: EffectSet.new(),
	Shift.Type.NIGHT: EffectSet.new(),
}
# Every set above, built once: stats and piercing are read on every label
# refresh, so the queries loop over this without building any arrays.
var _all_sets : Array[EffectSet] = [_permanent, _scoped[Shift.Type.DAY], _scoped[Shift.Type.NIGHT]]
# The instance id of the card that gave each effect it loses when that card
# leaves play (set_source()).
var _sources : Dictionary[RefCounted, int] = {}
# The amount per player creature of each Pack effect (set_per_creature()).
var _per_creature : Dictionary[RefCounted, int] = {}

# --- Changes ---

## A copy holding the same effects, by the same lifetimes and shifts, that
## can gain or lose effects without changing this one. The effect objects
## themselves are shared (CreatureStats.copy()).
func copy() -> CardEffects:
	var result := CardEffects.new()
	for i in _all_sets.size():
		result._all_sets[i].copy_from(_all_sets[i])
	result._sources = _sources.duplicate()
	result._per_creature = _per_creature.duplicate()
	return result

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
	_sources.erase(effect)
	_per_creature.erase(effect)

## Removes every effect.
func clear() -> void:
	for effects in _all_sets:
		effects.clear()
	_sources.clear()
	_per_creature.clear()

## Removes the effects scoped to every shift but `shift`, when the card
## switches to it.
func clear_scopes_except(shift: Shift.Type) -> void:
	for scope : Shift.Type in _scoped:
		if scope != shift:
			_scoped[scope].clear()

# --- Sources and counts ---

## Notes that `effect` was given by the card with instance id `source_id`
## and goes when that card leaves play (erase_from()).
func set_source(effect: RefCounted, source_id: int) -> void:
	_sources[effect] = source_id

## Removes every effect given by the card with instance id `source_id`
## (set_source()). Returns true if any was removed.
func erase_from(source_id: int) -> bool:
	var given : Array[RefCounted] = []
	for effect in _sources:
		if _sources[effect] == source_id:
			given.append(effect)
	for effect in given:
		erase(effect)
	return not given.is_empty()

## Notes that `modifier` is a Pack amount of `per_creature` per player
## creature, for recount().
func set_per_creature(modifier: StatModifier, per_creature: int) -> void:
	_per_creature[modifier] = per_creature

## Sets every Pack amount (set_per_creature()) to its amount per creature
## times `creatures`. Each is replaced by a new modifier rather than changed,
## since a copy shares its effect objects with its card: only call it on a
## copy (copy()); the card's own are kept counted by their ability
## (StatModifierAbility).
func recount(creatures: int) -> void:
	for effect : RefCounted in _per_creature.keys():
		var modifier := effect as StatModifier
		var per_creature := _per_creature[modifier]
		var recounted := modifier.with_amount(per_creature * creatures)
		for effects in _all_sets:
			effects.replace(modifier, recounted)
		_per_creature.erase(modifier)
		_per_creature[recounted] = per_creature
		if _sources.has(modifier):
			_sources[recounted] = _sources[modifier]
			_sources.erase(modifier)

# --- Queries ---

## The sum of the amounts of the effects of exactly class `type` counting in
## `shift`: StatModifier for the change to `shift`'s stat, Thorns,
## Poison, Brittle or Frail for the card's thorns or statuses then.
## Can be negative. They are StatModifiers too, but only the exact class
## counts, so they never count towards a stat.
func get_sum(type: Script, shift: Shift.Type) -> int:
	var total := 0
	for effects in _all_sets:
		total += effects.get_sum(type, shift)
	return total

## True if an effect of class `type` (e.g. Piercing) counts in `shift`.
func has(type: Script, shift: Shift.Type) -> bool:
	for effects in _all_sets:
		if effects.has(type, shift):
			return true
	return false

## Every effect that is a `type` (e.g. OnHit) counting in `shift`.
func get_all(type: Script, shift: Shift.Type) -> Array[RefCounted]:
	var found : Array[RefCounted] = []
	for effects in _all_sets:
		found.append_array(effects.get_all(type, shift))
	return found

## The effects of one lifetime, each by the shift it counts in.
class EffectSet extends RefCounted:
	var _by_shift : Dictionary[Shift.Type, Array] = {
		Shift.Type.DAY: [],
		Shift.Type.NIGHT: [],
	}

	## The sum of the amounts of the StatModifiers of exactly class `type`
	## counting in `shift`.
	func get_sum(type: Script, shift: Shift.Type) -> int:
		var total := 0
		for effect : RefCounted in _by_shift[shift]:
			if effect.get_script() == type:
				total += (effect as StatModifier).amount
		return total

	## Every effect that is a `type` counting in `shift`.
	func get_all(type: Script, shift: Shift.Type) -> Array[RefCounted]:
		var found : Array[RefCounted] = []
		for effect : RefCounted in _by_shift[shift]:
			if is_instance_of(effect, type):
				found.append(effect)
		return found

	## True if an effect of class `type` counts in `shift`.
	func has(type: Script, shift: Shift.Type) -> bool:
		for effect : RefCounted in _by_shift[shift]:
			if is_instance_of(effect, type):
				return true
		return false

	func add(effect: RefCounted, shift: Shift.Type) -> void:
		_by_shift[shift].append(effect)

	## Puts `new` in `old`'s place in every shift it counts in.
	func replace(old: RefCounted, new: RefCounted) -> void:
		for shift : Shift.Type in _by_shift:
			var index := _by_shift[shift].find(old)
			if index != -1:
				_by_shift[shift][index] = new

	## Replaces this set's effects with `other`'s (CardEffects.copy()).
	func copy_from(other: EffectSet) -> void:
		for shift : Shift.Type in _by_shift:
			_by_shift[shift] = other._by_shift[shift].duplicate()

	## Removes `effect` from every shift it counts in.
	func erase(effect: RefCounted) -> void:
		for shift : Shift.Type in _by_shift:
			_by_shift[shift].erase(effect)

	func clear() -> void:
		for shift : Shift.Type in _by_shift:
			_by_shift[shift].clear()
