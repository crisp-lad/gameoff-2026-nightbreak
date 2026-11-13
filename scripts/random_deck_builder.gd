## For testing: builds a random player deck from the cards in a folder,
## duplicates allowed, RARITY_COUNTS cards of each rarity. A rarity with no
## card in the pool is filled from the closest rarity below it that has one,
## else the closest above (CardData.filter_closest_rarity()). A new Run gets
## its deck from here (Run.new_random()).
class_name RandomDeckBuilder extends RefCounted

## How many cards of each rarity the deck gets.
const RARITY_COUNTS : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 4,
	CardData.Rarity.UNCOMMON: 3,
	CardData.Rarity.RARE: 2,
	CardData.Rarity.LEGENDARY: 1,
}
## The player's card pool.
const CARD_DIR := "res://resources/cards"

## Returns a random deck picked from the cards in CARD_DIR.
static func build() -> Array[CardData]:
	return pick_random_cards(load_card_pool(CARD_DIR))

## Returns every CardData resource in `dir`.
static func load_card_pool(dir: String) -> Array[CardData]:
	var pool : Array[CardData] = []
	pool.assign(ResourceFolder.load_all(dir).filter(
			func(resource: Resource) -> bool: return resource is CardData))
	return pool

## Returns RARITY_COUNTS cards picked at random from `pool`, grouped by rarity.
static func pick_random_cards(pool: Array[CardData]) -> Array[CardData]:
	var picked : Array[CardData] = []
	if pool.is_empty():
		push_error("RandomDeckBuilder: empty card pool")
		return picked
	for rarity : CardData.Rarity in RARITY_COUNTS:
		var options := CardData.filter_closest_rarity(pool, rarity,
				func(card: CardData) -> int: return card.rarity)
		for i in RARITY_COUNTS[rarity]:
			var card : CardData = options.pick_random()
			picked.append(card)
	return picked
