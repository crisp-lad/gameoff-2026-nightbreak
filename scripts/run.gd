## One run: the player fights monster after monster with the same deck, one
## game each, until they lose. Each win moves the run on to the next monster
## (advance()). The monsters get harder as the run goes on: MONSTERS_PER_RARITY
## COMMON monsters first, then UNCOMMON, then RARE, then LEGENDARY for the
## rest of the run (get_rarity()). Within a rarity, a monster isn't fought
## twice while one of that rarity hasn't been fought yet. A rarity with no
## monster in the pool is filled from the closest one that has
## (CardData.filter_closest_rarity()).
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

## The player's deck for the whole run. Shared CardData, so it must not be
## changed: each game's Deck gets a copy, which it shuffles.
var deck : Array[CardData] = []
## The monster of the current game, the next one to defeat.
var monster : MonsterData
## Monsters defeated this run, oldest first.
var defeated : Array[MonsterData] = []

var _monster_pool : Array[MonsterData] = []

# --- Lifecycle ---

## A run with the player deck `p_deck`, against monsters from `monster_pool`.
## Picks the first monster.
func _init(p_deck: Array[CardData], monster_pool: Array[MonsterData]) -> void:
	deck.assign(p_deck)
	_monster_pool.assign(monster_pool)
	monster = _pick_monster()

## A run with a random deck (RandomDeckBuilder) against the monsters in
## MONSTER_DIR.
static func new_random() -> Run:
	return Run.new(RandomDeckBuilder.build(), MonsterData.load_all(MONSTER_DIR))

# --- Monsters ---

## The rarity of the monster to fight next, from how many were defeated.
func get_rarity() -> CardData.Rarity:
	var remaining := defeated.size()
	for rarity : CardData.Rarity in MONSTERS_PER_RARITY:
		remaining -= MONSTERS_PER_RARITY[rarity]
		if remaining < 0:
			return rarity
	return CardData.Rarity.LEGENDARY

## Records `monster` as defeated and picks the next one. Call it once the
## player won the game against it.
func advance() -> void:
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
