## One run: the player fights monster after monster with the same deck, one
## game each, until they lose. Each win moves the run on to the next monster
## (advance()). The monsters get harder as the run goes on: MONSTERS_PER_RARITY
## COMMON monsters first, then UNCOMMON, then RARE, then LEGENDARY for the
## rest of the run (get_rarity()). Within a rarity, a monster isn't fought
## twice while one of that rarity hasn't been fought yet. A rarity with no
## monster in the pool is filled from the closest one that has
## (CardData.filter_closest_rarity()).
##
## Each win also earns a card: the player picks one of REWARD_CHOICES cards
## from the card pool (pick_rewards()), or skips it, and the card joins the
## deck for the rest of the run (advance()). Rarer cards show up more as more
## monsters are defeated (get_reward_weights()). Each win also lets the player
## remove one card from the deck. The deck never holds more than
## MAX_DECK_SIZE cards: once it is full, a reward can only be taken by
## removing a card for it (has_room()).
##
## Plain run state, with no node or scene: RunManager keeps the game's
## current run across scene reloads, and the simulator plays runs with it
## directly (tools/simulation.gd).
class_name Run extends RefCounted

## How many monsters of each rarity are fought before moving on to the next
## rarity. After them, every monster is LEGENDARY.
const MONSTERS_PER_RARITY : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 2,
	CardData.Rarity.UNCOMMON: 2,
	CardData.Rarity.RARE: 2,
}
## The monsters a random run picks from.
const MONSTER_DIR := "res://resources/monsters"
## How many cards a win offers to pick from.
const REWARD_CHOICES := 3
## The most cards the deck may hold. A reward that would go past it can't be
## taken (has_room()).
const MAX_DECK_SIZE := 20
## The weight of each rarity when a reward card's rarity is rolled is
## REWARD_BASE_WEIGHTS + REWARD_WEIGHTS_PER_DEFEAT × monsters defeated
## (counting the one just defeated), never below 0. A negative base keeps a
## rarity out until that many defeats have raised it above 0. With these:
## after the 1st monster about 59% COMMON, 35% UNCOMMON, 6% RARE; after the
## 4th 26/39/26/8%; from the 6th on no COMMON, and LEGENDARY keeps rising.
const REWARD_BASE_WEIGHTS : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 60,
	CardData.Rarity.UNCOMMON: 30,
	CardData.Rarity.RARE: 0,
	CardData.Rarity.LEGENDARY: -6,
}
const REWARD_WEIGHTS_PER_DEFEAT : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: -10,
	CardData.Rarity.UNCOMMON: 0,
	CardData.Rarity.RARE: 5,
	CardData.Rarity.LEGENDARY: 3,
}

## The player's deck for the whole run, which changes with each win: it gains
## the reward picked and loses the card removed (advance()).
## The CardData are shared, so they must not be changed: each game's Deck
## gets a copy of the array, which it shuffles.
var deck : Array[CardData] = []
## The monster of the current game, the next one to defeat.
var monster : MonsterData
## Monsters defeated this run, oldest first.
var defeated : Array[MonsterData] = []

var _monster_pool : Array[MonsterData] = []
# The cards a win offers (pick_rewards()).
var _card_pool : Array[CardData] = []

# --- Lifecycle ---

## A run with the player deck `p_deck`, against monsters from `monster_pool`.
## Wins offer cards from `card_pool`; none if it is empty. Picks the first
## monster.
func _init(p_deck: Array[CardData], monster_pool: Array[MonsterData],
		card_pool: Array[CardData] = []) -> void:
	deck.assign(p_deck)
	_monster_pool.assign(monster_pool)
	_card_pool.assign(card_pool)
	monster = _pick_monster()

## A run with a random deck (RandomDeckBuilder) against the monsters in
## MONSTER_DIR, with rewards from the player's card pool.
static func new_random() -> Run:
	var pool := RandomDeckBuilder.load_card_pool(RandomDeckBuilder.CARD_DIR)
	return Run.new(RandomDeckBuilder.pick_random_cards(pool), MonsterData.load_all(MONSTER_DIR), pool)

# --- Monsters ---

## The rarity of the monster to fight next, from how many were defeated.
func get_rarity() -> CardData.Rarity:
	var remaining := defeated.size()
	for rarity : CardData.Rarity in MONSTERS_PER_RARITY:
		remaining -= MONSTERS_PER_RARITY[rarity]
		if remaining < 0:
			return rarity
	return CardData.Rarity.LEGENDARY

## Records `monster` as defeated, removes the `removed` card the player chose
## (one of the deck's) from the deck, adds the `reward` they picked (one of
## pick_rewards()), and picks the next monster. Call it once the player won
## the game against it. No reward or no removed card (null) changes nothing
## there. A reward the deck has no room for (has_room()) is an error and is
## left out.
func advance(reward: CardData = null, removed: CardData = null) -> void:
	if removed != null and not deck.has(removed):
		push_error("Run: the removed card isn't in the deck")
	elif removed != null:
		deck.erase(removed)
	if reward != null and not has_room():
		push_error("Run: no room in the deck for the reward")
	elif reward != null:
		deck.append(reward)
	defeated.append(monster)
	monster = _pick_monster()

# A random monster of get_rarity(), preferring one not defeated yet. Null
# (an error) if the pool is empty.
func _pick_monster() -> MonsterData:
	if _monster_pool.is_empty():
		push_error("Run: no monster to fight")
		return null
	var options := CardData.filter_closest_rarity(_monster_pool, get_rarity(),
			func(option: MonsterData) -> int: return option.get_rarity())
	var fresh := options.filter(func(option: MonsterData) -> bool: return not defeated.has(option))
	var picked : MonsterData = (fresh if not fresh.is_empty() else options).pick_random()
	return picked

# --- Rewards ---

## Whether the deck has room for a reward card (MAX_DECK_SIZE) once the
## `removed` card, if any, is taken out of it.
func has_room(removed: CardData = null) -> bool:
	return deck.size() - (1 if removed != null else 0) < MAX_DECK_SIZE

## The weight of each rarity for the cards offered for defeating the current
## monster (REWARD_BASE_WEIGHTS), from how many monsters that makes defeated.
func get_reward_weights() -> Dictionary[CardData.Rarity, int]:
	var defeats := defeated.size() + 1
	var weights : Dictionary[CardData.Rarity, int] = {}
	for rarity : CardData.Rarity in REWARD_BASE_WEIGHTS:
		weights[rarity] = maxi(0, REWARD_BASE_WEIGHTS[rarity] + REWARD_WEIGHTS_PER_DEFEAT[rarity] * defeats)
	return weights

## Returns REWARD_CHOICES different cards from the card pool to pick from for
## defeating the current monster, each of a rarity rolled with
## get_reward_weights(). A rarity with no card left to offer is filled from
## the closest one that has (CardData.filter_closest_rarity()). Fewer if the
## pool is smaller, none if it is empty.
func pick_rewards() -> Array[CardData]:
	var weights := get_reward_weights()
	var pool := _card_pool.duplicate()
	var picked : Array[CardData] = []
	while picked.size() < REWARD_CHOICES and not pool.is_empty():
		var options := CardData.filter_closest_rarity(pool, _roll_rarity(weights),
				func(card: CardData) -> int: return card.rarity)
		var card : CardData = options.pick_random()
		picked.append(card)
		pool.erase(card)
	return picked

# A rarity picked at random, each as likely as its weight in `weights`.
func _roll_rarity(weights: Dictionary[CardData.Rarity, int]) -> CardData.Rarity:
	var total := 0
	for weight : int in weights.values():
		total += weight
	var roll := randi_range(1, total)
	for rarity : CardData.Rarity in weights:
		roll -= weights[rarity]
		if roll <= 0:
			return rarity
	return CardData.Rarity.COMMON
