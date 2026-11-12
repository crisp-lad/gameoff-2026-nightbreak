## For testing: fills its exported `deck` with a random pick of the cards in
## `card_pool_dir`, duplicates allowed, RARITY_COUNTS cards of each rarity. A
## rarity with no card in the pool is filled from the closest rarity below it
## that has one, else the closest above. Runs in _ready, which comes before
## Game emits game_started, so the deck's own shuffle on game start mixes the
## picked cards.
class_name RandomDeckBuilder extends Node

## How many cards of each rarity the deck gets.
const RARITY_COUNTS : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 4,
	CardData.Rarity.UNCOMMON: 3,
	CardData.Rarity.RARE: 2,
	CardData.Rarity.LEGENDARY: 1,
}

## Set in the scene.
@export var deck : Deck
## Folder of CardData resources to pick from.
@export_dir var card_pool_dir : String = "res://resources/cards"

# --- Lifecycle ---

func _ready() -> void:
	deck.cards = pick_random_cards(load_card_pool(card_pool_dir))

# --- Building ---

## Returns every CardData resource in `dir`.
static func load_card_pool(dir: String) -> Array[CardData]:
	var pool : Array[CardData] = []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			continue
		var card := load(dir.path_join(file)) as CardData
		if card != null:
			pool.append(card)
	return pool

## Returns RARITY_COUNTS cards picked at random from `pool`, grouped by rarity.
static func pick_random_cards(pool: Array[CardData]) -> Array[CardData]:
	var picked : Array[CardData] = []
	if pool.is_empty():
		push_error("RandomDeckBuilder: empty card pool")
		return picked
	for rarity : CardData.Rarity in RARITY_COUNTS:
		var options := _closest_rarity_cards(pool, rarity)
		for i in RARITY_COUNTS[rarity]:
			var card : CardData = options.pick_random()
			picked.append(card)
	return picked

# The pool's cards of `rarity`, or of the closest rarity below it that has
# any, else the closest above. `pool` must not be empty.
static func _closest_rarity_cards(pool: Array[CardData], rarity: CardData.Rarity) -> Array[CardData]:
	var order : Array = range(rarity, -1, -1) + range(rarity + 1, CardData.Rarity.size())
	var cards_of_rarity : Array[CardData] = []
	for r : int in order:
		cards_of_rarity.assign(pool.filter(func(card: CardData) -> bool: return card.rarity == r))
		if not cards_of_rarity.is_empty():
			break
	return cards_of_rarity
