## A run's starting deck: deck_size() cards, all of RARITY. Rarer cards only
## join the deck as rewards for defeating monsters (Run.pick_rewards()).
##
## The player either gets a random deck or, once the deck builder is
## unlocked (Progress, DeckBuilder), builds one (refusal(), is_complete()):
## deck_size() cards of RARITY, at most MAX_COPIES of each card, in the
## random deck's shape, TYPE_COUNTS cards of each type. Building any deck as
## strong as the best commons allow made the first UNCOMMON monsters too easy
## (99% won against 81% for random decks, 94% in this shape). Once the
## player has defeated the boss, neither limit applies (Unlock.Feature.FREE_DECK,
## `free_deck`): any deck_size() cards of RARITY, copies too.
##
## A random deck (random(), fill_random()) has TYPE_COUNTS cards of each
## type, duplicates allowed. If the pool has no card of RARITY for a type,
## the closest rarity that has one is used instead
## (CardData.filter_closest_rarity()); if it has no card of a type at all,
## that type's cards are picked from the whole pool, so the deck always gets
## deck_size() cards. fill_random() also completes a deck the player started
## building, keeping their cards and, for them, MAX_COPIES.
##
## Both pick from the cards the player can get: the card pool less the cards
## of unlocks not reached yet (load_available_pool(), Progress). The tools
## and the gallery read the whole pool (load_card_pool()).
class_name StartingDeck extends RefCounted

## Why a card can't be added to a deck being built (refusal()).
enum Refusal { NONE, RARITY, FULL, COPIES, TYPE }

## How many cards of each type a random deck gets, and a built one until the
## shape is lifted.
const TYPE_COUNTS : Dictionary[CardData.Type, int] = {
	CardData.Type.CREATURE: 5,
	CardData.Type.MODIFIER: 3,
	CardData.Type.INSTANCE: 2,
}
## The rarity of every card in the deck.
const RARITY := CardData.Rarity.COMMON
## The most copies of one card a built deck may hold.
const MAX_COPIES := 2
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

## Why the player may not add `card` to the `deck` they are building, or
## NONE if they may: it isn't of RARITY, the deck is full, or (unless
## `free_deck`) it holds MAX_COPIES of it already, or TYPE_COUNTS of its type.
static func refusal(deck: Array[CardData], card: CardData, free_deck: bool) -> Refusal:
	if card.rarity != RARITY:
		return Refusal.RARITY
	if deck.size() >= deck_size():
		return Refusal.FULL
	if free_deck:
		return Refusal.NONE
	if deck.count(card) >= MAX_COPIES:
		return Refusal.COPIES
	if count_of_type(deck, card.type) >= TYPE_COUNTS[card.type]:
		return Refusal.TYPE
	return Refusal.NONE

## Whether `deck` is a whole starting deck the player may start a run with:
## deck_size() cards that could each have been added (refusal()).
static func is_complete(deck: Array[CardData], free_deck: bool) -> bool:
	if deck.size() != deck_size():
		return false
	for i in deck.size():
		var others : Array[CardData] = deck.duplicate()
		others.remove_at(i)
		# A full deck refuses as FULL: check each card against the rest.
		if refusal(others, deck[i], free_deck) != Refusal.NONE:
			return false
	return true

## How many cards of `type` `deck` holds.
static func count_of_type(deck: Array[CardData], type: CardData.Type) -> int:
	return deck.filter(func(card: CardData) -> bool: return card.type == type).size()

# --- Random ---

## Returns a random deck picked from the cards the player can get.
static func random() -> Array[CardData]:
	return fill_random([], load_available_pool())

## Returns `partial` (kept as it is, in order) with random cards of `pool`
## added up to deck_size(): first up to TYPE_COUNTS of each type, counting
## the cards `partial` already has, then of any type if `partial` has more
## of a type than TYPE_COUNTS. With `max_copies` above 0, no card is added
## past that many copies while another card can be.
static func fill_random(partial: Array[CardData], pool: Array[CardData], max_copies := 0) -> Array[CardData]:
	var picked : Array[CardData] = partial.duplicate()
	if pool.is_empty():
		push_error("StartingDeck: empty card pool")
		return picked
	for type : CardData.Type in TYPE_COUNTS:
		var missing := TYPE_COUNTS[type] - count_of_type(partial, type)
		var of_type : Array[CardData] = []
		of_type.assign(pool.filter(func(card: CardData) -> bool: return card.type == type))
		for i in mini(missing, deck_size() - picked.size()):
			picked.append(_pick(of_type if not of_type.is_empty() else pool, picked, max_copies))
	while picked.size() < deck_size():
		picked.append(_pick(pool, picked, max_copies))
	return picked

# A random card of `options`, of RARITY or the closest rarity it has, not one
# `picked` holds `max_copies` of (if above 0) while another is left.
static func _pick(options: Array[CardData], picked: Array[CardData], max_copies: int) -> CardData:
	var allowed := options
	if max_copies > 0:
		var below := options.filter(func(card: CardData) -> bool: return picked.count(card) < max_copies)
		if not below.is_empty():
			allowed = []
			allowed.assign(below)
	var closest := CardData.filter_closest_rarity(allowed, RARITY,
			func(card: CardData) -> int: return card.rarity)
	var card : CardData = closest.pick_random()
	return card
