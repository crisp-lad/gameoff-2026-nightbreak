## Static definition of a card: its type, its life, its day/night stats and
## abilities. Shared by every Card node made from it, so it must never be
## changed at runtime; per-card state (modifiers, active shift) lives on Card.
## Only CREATURE cards have stats; MODIFIER and INSTANCE cards only have
## abilities. @tool so the inspector hides the stat fields for them.
## A MODIFIER, and an INSTANCE whose ability for the shift it is played in
## affects creatures, is played on a creature (is_played_on_creature()).
@tool
class_name CardData extends Resource

enum Type { CREATURE, MODIFIER, INSTANCE }

## How strong the card is, judged from its stats and abilities. BOSS is for
## monsters only (docs/monster_guide.md): no player card has it, and the
## reward weights (Run.REWARD_BASE_WEIGHTS) never roll it.
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY, BOSS }

## Shown at the top of the card's middle band.
@export var display_name : String
@export var type : Type:
	set(value):
		type = value
		notify_property_list_changed()
@export var rarity : Rarity = Rarity.COMMON
## Picture filling the card's front behind its text, in the card's 11:19
## ratio (tools/crop_cards.gd makes it). Optional: without it, the card
## shows Card.default_art, or else its type's CardFace.DEFAULT_ARTS.
@export var art : Texture2D
## The damage the card can take before it dies, the same in both shifts
## (Card.get_max_life()). The day and night stats are its damage and armor
## instead: each shift's stat is the damage it deals then, and the other
## shift's stat is its armor then (Card.get_damage(), Card.get_armor()).
@export var life : int = 1
@export var day_stat : int = 0
@export var day_ability : Ability
@export var night_stat : int = 0
@export var night_ability : Ability

# --- Stats and abilities ---

## True only for CREATURE cards, the only type with stats.
func has_stats() -> bool:
	return type == Type.CREATURE

## Returns the base stat for the given shift, or 0 for cards without stats
## (even if a stat was set before the type was changed).
func get_stat(shift: Shift.Type) -> int:
	if not has_stats():
		return 0
	return day_stat if shift == Shift.Type.DAY else night_stat

## Returns the card's life, or 0 for cards without stats (even if a life was
## set before the type was changed).
func get_life() -> int:
	return life if has_stats() else 0

## Returns the ability for the given shift, or null if there is none.
func get_ability(shift: Shift.Type) -> Ability:
	return day_ability if shift == Shift.Type.DAY else night_ability

# --- Play rules ---

## True for CREATURE and MODIFIER cards, which stay in play and whose effects
## only last while the card is in play and during the shift they were
## triggered in. False for INSTANCE cards, which leave play as soon as their
## ability resolves, so their effects are permanent.
func is_persistent() -> bool:
	return type != Type.INSTANCE

## True if the card must be played in `shift` on a creature, which it then
## stays attached to (Card.get_host()): every MODIFIER, and an INSTANCE whose
## ability for `shift` affects creatures (Ability.affects_creatures()). Its
## abilities act from that creature, so it can only ever affect creatures. A
## MODIFIER leaves play with its creature, and stays in play through both
## shifts, so it always goes on a creature. An INSTANCE resolves right away
## and only triggers the ability for the shift it is played in, so only that
## one counts: one that only acts elsewhere then (e.g. drawing) can be played
## anywhere in the play area, even if its other shift's ability affects
## creatures.
func is_played_on_creature(shift: Shift.Type) -> bool:
	match type:
		Type.MODIFIER:
			return true
		Type.INSTANCE:
			var ability := get_ability(shift)
			return ability != null and ability.affects_creatures()
	return false

# --- Rarity ---

## Returns the items of `items` (cards, monsters...) whose rarity, given by
## `rarity_of(item) -> int`, is `rarity`. If none is, those of the closest
## rarity below it that has any, else of the closest above. Empty only if
## `items` is. Shared by everything that picks by rarity from a pool that
## may lack one (RandomDeckBuilder, Run).
static func filter_closest_rarity(items: Array, _rarity: Rarity, rarity_of: Callable) -> Array:
	var order : Array = range(_rarity, -1, -1) + range(_rarity + 1, Rarity.size())
	for r : int in order:
		var matching := items.filter(func(item: Variant) -> bool: return rarity_of.call(item) == r)
		if not matching.is_empty():
			return matching
	return []

## Returns the cards of `cards` of `p_rarity`, sorted by type, then name:
## the order the card gallery (CardGallery) and the card table tool list them
## in.
static func of_rarity(cards: Array[CardData], p_rarity: Rarity) -> Array[CardData]:
	var tier : Array[CardData] = []
	tier.assign(cards.filter(func(card: CardData) -> bool: return card.rarity == p_rarity))
	tier.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.type < b.type if a.type != b.type else a.display_name < b.display_name)
	return tier

# --- Editor ---

func _validate_property(property: Dictionary) -> void:
	if not has_stats() and property.name in [&"life", &"day_stat", &"night_stat"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR
