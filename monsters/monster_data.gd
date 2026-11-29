## Static definition of a monster to play against: the card it always plays
## first, face up, and the deck it plays face down after it. Shared, so it must
## never be changed at runtime; Monster shuffles a copy of the deck.
class_name MonsterData extends Resource

## How many cards a monster's deck holds for its rarity (get_rarity()), one
## more life each (docs/monster_guide.md).
const DECK_SIZES : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 1,
	CardData.Rarity.UNCOMMON: 2,
	CardData.Rarity.RARE: 3,
	CardData.Rarity.LEGENDARY: 4,
	CardData.Rarity.BOSS: 10,
}

## Played first, revealed, at the left end of the monster's play area. Must be
## a CREATURE with no player-only ability (is_valid_starting_card()).
@export var starting_card : CardData
## Shuffled and played face down to the right of the starting card. Only
## MODIFIER and INSTANCE cards with no player-only ability
## (is_valid_deck_card()), DECK_SIZES[rarity] of them.
@export var deck : Array[CardData]

## How strong the monster is: its starting card's rarity
## (docs/monster_guide.md).
func get_rarity() -> CardData.Rarity:
	return starting_card.rarity

## Returns every MonsterData resource in `dir`.
static func load_all(dir: String) -> Array[MonsterData]:
	var monsters : Array[MonsterData] = []
	monsters.assign(ResourceFolder.load_all(dir).filter(
			func(resource: Resource) -> bool: return resource is MonsterData))
	return monsters

## Returns the monsters of `monsters` of `rarity`, in the order given.
static func of_rarity(monsters: Array[MonsterData], rarity: CardData.Rarity) -> Array[MonsterData]:
	var tier : Array[MonsterData] = []
	tier.assign(monsters.filter(func(monster: MonsterData) -> bool: return monster.get_rarity() == rarity))
	return tier

## True if `card` can be a monster's starting card: a CREATURE with no
## player-only ability (_is_for_monsters()).
static func is_valid_starting_card(card: CardData) -> bool:
	return card != null and card.has_stats() and _is_for_monsters(card)

## True if `card` can be in a monster's deck: a MODIFIER or an INSTANCE with
## no player-only ability (_is_for_monsters()).
static func is_valid_deck_card(card: CardData) -> bool:
	return card != null and not card.has_stats() and _is_for_monsters(card)

# True if neither of `card`'s abilities is player-only
# (Ability.is_for_monsters()), e.g. PlayerKillAbility.
static func _is_for_monsters(card: CardData) -> bool:
	for shift : Shift.Type in Shift.Type.values():
		var ability := card.get_ability(shift)
		if ability != null and not ability.is_for_monsters():
			return false
	return true
