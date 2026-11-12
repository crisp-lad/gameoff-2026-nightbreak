## Static definition of a card: its type and its day/night stats and
## abilities. Shared by every Card node made from it, so it must never be
## changed at runtime; per-card state (modifiers, active shift) lives on Card.
## Only CREATURE cards have stats; MODIFIER and INSTANCE cards only have
## abilities. @tool so the inspector hides the stat fields for them.
@tool
class_name CardData extends Resource

enum Type { CREATURE, MODIFIER, INSTANCE }

## How strong the card is, judged from its stats and abilities.
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY }

@export var type : Type:
	set(value):
		type = value
		notify_property_list_changed()
@export var rarity : Rarity = Rarity.COMMON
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
	if has_stats():
		return
	if property.name in [&"day_stat", &"night_stat"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR
	elif property.name in [&"day_ability", &"night_ability"]:
		property.hint_string = ",".join(_abilities_without_stats())

## Names of the ability classes the inspector offers for cards without stats:
## every non-abstract Ability whose needs_stats() is false. The picker also
## offers each listed class's subclasses, so an ability that needs stats must
## not extend one that doesn't (StatModifierAbility needs stats for this
## reason, and AdjacentStatModifierAbility overrides it back).
static func _abilities_without_stats() -> PackedStringArray:
	var names := PackedStringArray()
	for info in ProjectSettings.get_global_class_list():
		var script := load(info["path"] as String) as Script
		if script == null or script.is_abstract() or not _is_ability(script):
			continue
		if not script.call(&"needs_stats"):
			names.append(info["class"] as String)
	return names

static func _is_ability(script: Script) -> bool:
	while script != null:
		if script.get_global_name() == &"Ability":
			return true
		script = script.get_base_script()
	return false
