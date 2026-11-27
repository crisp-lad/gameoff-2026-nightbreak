## Loads every resource file in a folder (not its subfolders). Shared by
## everything that picks from a folder (RandomDeckBuilder.load_card_pool(),
## MonsterData.load_all(), ShaderWarmup).
class_name ResourceFolder

## Returns every resource in `dir`.
static func load_all(dir: String) -> Array[Resource]:
	var resources : Array[Resource] = []
	for path in list_paths(dir):
		var resource := load(path)
		if resource != null:
			resources.append(resource)
	return resources

## Returns the paths of the files in `dir`, without loading them.
static func list_paths(dir: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for file in ResourceLoader.list_directory(dir):
		if not file.ends_with("/"):
			paths.append(dir.path_join(file))
	return paths
