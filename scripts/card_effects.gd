## The effects (StatModifier, Protection) held by a Card for one lifetime,
## each by the shift it counts in: a modifier's stat, or the shift a
## protection blocks attacks in. One that counts in both shifts is held for
## both. Card keeps one set for effects that last until removed and one per
## shift for those removed when the card leaves that shift.
class_name CardEffects extends RefCounted

var _day : Array[RefCounted] = []
var _night : Array[RefCounted] = []

## The effects that count in `shift`, oldest first. The array itself, not a
## copy.
func get_for(shift: Shift.Type) -> Array[RefCounted]:
	return _day if shift == Shift.Type.DAY else _night

func add(effect: RefCounted, shift: Shift.Type) -> void:
	get_for(shift).append(effect)

## Removes `effect` from every shift it counts in.
func erase(effect: RefCounted) -> void:
	_day.erase(effect)
	_night.erase(effect)

func clear() -> void:
	_day.clear()
	_night.clear()
