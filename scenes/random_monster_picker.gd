## For testing: sets its exported `monster`'s data to a random MonsterData
## from `monster_dir`. Runs in _ready, which comes before Game emits
## game_started, so the monster plays the picked monster's cards.
class_name RandomMonsterPicker extends Node

## Set in the scene.
@export var monster : Monster
## Folder of MonsterData resources to pick from.
@export_dir var monster_dir : String = "res://resources/monsters"

func _ready() -> void:
	var monsters := load_monsters(monster_dir)
	if monsters.is_empty():
		push_error("RandomMonsterPicker: no monster in " + monster_dir)
		return
	monster.data = monsters.pick_random()

## Returns every MonsterData resource in `dir`.
static func load_monsters(dir: String) -> Array[MonsterData]:
	var monsters : Array[MonsterData] = []
	monsters.assign(ResourceFolder.load_all(dir).filter(
			func(resource: Resource) -> bool: return resource is MonsterData))
	return monsters
