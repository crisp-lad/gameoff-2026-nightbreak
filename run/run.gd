## One run: the player fights monster after monster with the same deck, one
## game each, until they lose or defeat the boss, which wins the whole game.
## Each win moves the run on to the next monster (advance()). The monsters
## get harder as the run goes on: MONSTERS_PER_RARITY COMMON monsters first,
## then UNCOMMON, then RARE, then LEGENDARY (2:2:2:4) (get_rarity()). Once
## those 10 are defeated, the player chooses after each win whether to fight
## the boss next (can_fight_boss(), advance()) or another EXTRA_RARITY
## monster to grow their deck first, so the boss is met with 10 rewards or
## more. Within a rarity, a monster isn't fought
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
## directly (tools/simulator/simulation.gd).
class_name Run extends RefCounted

## How many monsters of each rarity are fought before moving on to the next
## rarity, in this order. After them, the boss can be fought.
const MONSTERS_PER_RARITY : Dictionary[CardData.Rarity, int] = {
	CardData.Rarity.COMMON: 2,
	CardData.Rarity.UNCOMMON: 2,
	CardData.Rarity.RARE: 2,
	CardData.Rarity.LEGENDARY: 4,
}
## The rarity of the monsters after those of MONSTERS_PER_RARITY, until the
## player chooses to fight the boss.
const EXTRA_RARITY := CardData.Rarity.LEGENDARY
## The rarity of the boss, whose defeat wins the game.
const BOSS_RARITY := CardData.Rarity.BOSS
## The monsters a random run picks from.
const MONSTER_DIR := "res://monsters/pool"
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
## True once the player chose to fight the boss (advance()), so the current
## monster is the boss (is_boss_fight()).
var fighting_boss := false
## True once the run counted as played (Progress.record_run_played()): at
## its first lost fight, which the player may retry, or the boss's defeat.
## Set by RunManager, saved with the run, so it counts only once.
var counted := false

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

## A run with the player's `starting` deck, against the monsters in
## MONSTER_DIR, with rewards from the cards the player can get
## (StartingDeck.load_available_pool()). Random cards fill the deck up to a
## whole starting deck (StartingDeck.fill_random()), so with no cards it is
## a random one.
static func new_with_deck(starting: Array[CardData] = []) -> Run:
	var pool := StartingDeck.load_available_pool()
	return Run.new(StartingDeck.fill_random(starting, pool), MonsterData.load_all(MONSTER_DIR), pool)

## A run with a random starting deck (new_with_deck()).
static func new_random() -> Run:
	return new_with_deck()

# --- Monsters ---

## The rarity of the monster to fight next, from how many were defeated and
## whether the player chose the boss.
func get_rarity() -> CardData.Rarity:
	if fighting_boss:
		return BOSS_RARITY
	var remaining := defeated.size()
	for rarity : CardData.Rarity in MONSTERS_PER_RARITY:
		remaining -= MONSTERS_PER_RARITY[rarity]
		if remaining < 0:
			return rarity
	return EXTRA_RARITY

## Whether winning the current fight lets the player fight the boss next:
## every monster of MONSTERS_PER_RARITY is then defeated, and this fight
## isn't the boss's.
func can_fight_boss() -> bool:
	var scheduled := 0
	for count : int in MONSTERS_PER_RARITY.values():
		scheduled += count
	return not is_boss_fight() and get_fight_number() >= scheduled

## The current game's number in the run, from 1: one more than the monsters
## defeated.
func get_fight_number() -> int:
	return defeated.size() + 1

## Whether the current monster is a boss: defeating it wins the game.
func is_boss_fight() -> bool:
	return monster != null and monster.get_rarity() == BOSS_RARITY

## Records `monster` as defeated, removes the `removed` card the player chose
## (one of the deck's) from the deck, adds the `reward` they picked (one of
## pick_rewards()), and picks the next monster: the boss if `fight_boss`,
## which only can_fight_boss() allows. Call it once the player won the game
## against a monster other than the boss; defeating the boss ends the run
## (RunManager). No reward or no removed card (null) changes nothing there. A
## reward the deck has no room for (has_room()) is an error and is left out,
## and so is a `fight_boss` can_fight_boss() doesn't allow.
func advance(reward: CardData = null, removed: CardData = null, fight_boss: bool = false) -> void:
	if fight_boss and not can_fight_boss():
		push_error("Run: the boss can't be fought yet")
	elif fight_boss:
		fighting_boss = true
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
				func(_card: CardData) -> int: return _card.rarity)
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
