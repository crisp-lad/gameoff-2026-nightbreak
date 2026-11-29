## A run's starting deck: deck_size() cards, all of RARITY. Rarer cards only
## join the deck as rewards for defeating monsters (Run.pick_rewards()).
##
## The player either gets a random deck or, once the deck builder is
## unlocked (Progress, DeckBuilder), builds one: any deck_size() cards of
## RARITY, of any types, duplicates allowed (can_add(), is_complete()).
##
## A random deck (random(), fill_random()) has TYPE_COUNTS cards of each
## type, duplicates allowed. If the pool has no card of RARITY for a type,
## the closest rarity that has one is used instead
## (CardData.filter_closest_rarity()); if it has no card of a type at all,
## that type's cards are picked from the whole pool, so the deck always gets
## deck_size() cards. fill_random() also completes a deck the player started
## building, keeping their cards.
##
## Both pick from the cards the player can get: the card pool less the cards
## of unlocks not reached yet (load_available_pool(), Progress). The tools
## and the gallery read the whole pool (load_card_pool()).
class_name StartingDeck extends RefCounted

## How many cards of each type a random deck gets.
const TYPE_COUNTS : Dictionary[CardData.Type, int] = {
	CardData.Type.CREATURE: 5,
	CardData.Type.MODIFIER: 3,
	CardData.Type.INSTANCE: 2,
}
## The rarity of every card in the deck.
const RARITY := CardData.Rarity.COMMON
## The player's card pool.
const CARD_DIR := "res://cards/pool"

# --- Pool ---

## Returns every CardData resource in `dir`.
static func load_card_pool(dir: String) -> Array[CardData]:
	var pool : Array[CardData] = []
	pool.assign(ResourceFolder.load_all(dir).filter(
			func(resource: Resource) -> bool: return resource is CardData))
	return pool

## The cards of CARD_DIR the player can get: those no locked unlock holds
## (Progress.get_available()).
static func load_available_pool() -> Array[CardData]:
	return Progress.get_available(load_card_pool(CARD_DIR))

# --- Rules ---

## How many cards the deck gets: TYPE_COUNTS added up.
static func deck_size() -> int:
	var size := 0
	for count : int in TYPE_COUNTS.values():
		size += count
	return size

## Whether the player may add `card` to the `deck` they are building: it is
## of RARITY and the deck isn't full.
static func can_add(deck: Array[CardData], card: CardData) -> bool:
	return card.rarity == RARITY and deck.size() < deck_size()

## Whether `deck` is a whole starting deck the player may start a run with.
static func is_complete(deck: Array[CardData]) -> bool:
	return deck.size() == deck_size() and deck.all(func(card: CardData) -> bool: return card.rarity == RARITY)

# --- Random ---

## Returns a random deck picked from the cards the player can get.
static func random() -> Array[CardData]:
	return fill_random([], load_available_pool())

## Returns `partial` (kept as it is, in order) with random cards of `pool`
## added up to deck_size(): first up to TYPE_COUNTS of each type, counting
## the cards `partial` already has, then of any type if `partial` has more
## of a type than TYPE_COUNTS.
static func fill_random(partial: Array[CardData], pool: Array[CardData]) -> Array[CardData]:
	var picked : Array[CardData] = partial.duplicate()
	if pool.is_empty():
		push_error("StartingDeck: empty card pool")
		return picked
	for type : CardData.Type in TYPE_COUNTS:
		var missing := TYPE_COUNTS[type] - partial.filter(func(card: CardData) -> bool: return card.type == type).size()
		var of_type : Array[CardData] = []
		of_type.assign(pool.filter(func(card: CardData) -> bool: return card.type == type))
		for i in mini(missing, deck_size() - picked.size()):
			picked.append(_pick(of_type if not of_type.is_empty() else pool))
	while picked.size() < deck_size():
		picked.append(_pick(pool))
	return picked

# A random card of `options`, of RARITY or the closest rarity it has.
static func _pick(options: Array[CardData]) -> CardData:
	var closest := CardData.filter_closest_rarity(options, RARITY,
			func(card: CardData) -> int: return card.rarity)
	var card : CardData = closest.pick_random()
	return card
