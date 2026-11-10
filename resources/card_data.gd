## Static definition of a card: its type and its day/night stats and
## abilities. Shared by every Card node made from it, so it must never be
## changed at runtime; per-card state (modifiers, active shift) lives on Card.
class_name CardData extends Resource

enum Type { CREATURE, MODIFIER, INSTANCE }

@export var type : Type
@export var day_stat : int = 0
@export var day_ability : Ability
@export var night_stat : int = 0
@export var night_ability : Ability

func get_stat(shift: Shift.Type) -> int:
	return day_stat if shift == Shift.Type.DAY else night_stat

## True for CREATURE and MODIFIER cards, whose effects only last while the
## card is in play and during the shift they were triggered in. False for
## INSTANCE cards, whose effects are permanent.
func is_persistent() -> bool:
	return type != Type.INSTANCE

## Returns the ability for the given shift, or null if there is none.
func get_ability(shift: Shift.Type) -> Ability:
	return day_ability if shift == Shift.Type.DAY else night_ability
