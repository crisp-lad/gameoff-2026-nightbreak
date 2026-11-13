## Loads every resource file in a folder (not its subfolders). Shared by
## everything that picks from a folder (RandomDeckBuilder.load_card_pool(),
## MonsterData.load_all()).
class_name ResourceFolder

## Returns every resource in `dir`.
static func load_all(dir: String) -> Array[Resource]:
	var resources : Array[Resource] = []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			continue
		var resource := load(dir.path_join(file))
		if resource != null:
			resources.append(resource)
	return resources
