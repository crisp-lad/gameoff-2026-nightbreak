## Static definition of a card: its type and its day/night stats and
## abilities. Shared by every Card node made from it, so it must never be
## changed at runtime; per-card state (modifiers, active shift) lives on Card.
## Only CREATURE cards have stats; MODIFIER and INSTANCE cards only have
## abilities. @tool so the inspector hides the stat fields for them.
@tool
class_name CardData extends Resource

enum Type { CREATURE, MODIFIER, INSTANCE }

@export var type : Type:
	set(value):
		type = value
		notify_property_list_changed()
@export var day_stat : int = 0
@export var day_ability : Ability
@export var night_stat : int = 0
@export var night_ability : Ability

## True only for CREATURE cards, the only type with stats.
func has_stats() -> bool:
	return type == Type.CREATURE

## Returns the base stat for the given shift, or 0 for cards without stats
## (even if a stat was set before the type was changed).
func get_stat(shift: Shift.Type) -> int:
	if not has_stats():
		return 0
	return day_stat if shift == Shift.Type.DAY else night_stat

## True for CREATURE and MODIFIER cards, which stay in play and whose effects
## only last while the card is in play and during the shift they were
## triggered in. False for INSTANCE cards, which leave play as soon as their
## ability resolves, so their effects are permanent.
func is_persistent() -> bool:
	return type != Type.INSTANCE

## Returns the ability for the given shift, or null if there is none.
func get_ability(shift: Shift.Type) -> Ability:
	return day_ability if shift == Shift.Type.DAY else night_ability

func _validate_property(property: Dictionary) -> void:
	if not has_stats() and property.name in [&"day_stat", &"night_stat"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR
