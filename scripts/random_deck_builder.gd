## Builds a run's starting deck (Run.new_random()): random cards from a
## folder, duplicates allowed, TYPE_COUNTS cards of each type, all of RARITY.
## If the pool has no card of RARITY for a type, the closest rarity that has
## one is used instead (CardData.filter_closest_rarity()); if it has no card
## of a type at all, that type's cards are picked from the whole pool, so the
## deck always gets deck_size() cards. Rarer cards only join the deck as
## rewards for defeating monsters (Run.pick_rewards()).
class_name RandomDeckBuilder extends RefCounted

## How many cards of each type the deck gets.
const TYPE_COUNTS : Dictionary[CardData.Type, int] = {
	CardData.Type.CREATURE: 5,
	CardData.Type.MODIFIER: 3,
	CardData.Type.INSTANCE: 2,
}
## The rarity of every card in the deck.
const RARITY := CardData.Rarity.COMMON
## The player's card pool.
const CARD_DIR := "res://resources/cards"

## How many cards the deck gets: TYPE_COUNTS added up.
static func deck_size() -> int:
	var size := 0
	for count : int in TYPE_COUNTS.values():
		size += count
	return size

## Returns a random deck picked from the cards in CARD_DIR.
static func build() -> Array[CardData]:
	return pick_random_cards(load_card_pool(CARD_DIR))

## Returns every CardData resource in `dir`.
static func load_card_pool(dir: String) -> Array[CardData]:
	var pool : Array[CardData] = []
	pool.assign(ResourceFolder.load_all(dir).filter(
			func(resource: Resource) -> bool: return resource is CardData))
	return pool

## Returns TYPE_COUNTS cards of RARITY picked at random from `pool`, grouped
## by type.
static func pick_random_cards(pool: Array[CardData]) -> Array[CardData]:
	var picked : Array[CardData] = []
	if pool.is_empty():
		push_error("RandomDeckBuilder: empty card pool")
		return picked
	for type : CardData.Type in TYPE_COUNTS:
		var of_type : Array = pool.filter(func(card: CardData) -> bool: return card.type == type)
		if of_type.is_empty():
			of_type = pool
		var options := CardData.filter_closest_rarity(of_type, RARITY,
				func(card: CardData) -> int: return card.rarity)
		for i in TYPE_COUNTS[type]:
			var card : CardData = options.pick_random()
			picked.append(card)
	return picked
