## Base class for scenes that are shared between sides and told apart by
## `side` (Deck, Hand, PlayArea).
class_name SideNode extends Node2D

## Every SideNode joins this group, so find() can look any of them up.
const GROUP := &"side_nodes"

@export var side : Side.Type

# Joined in _init, not _ready: a subclass that overrides _ready without
# calling super() would silently skip it. A node can join a group before it
# enters the tree.
func _init() -> void:
	add_to_group(GROUP)

## Returns the node of class `type` whose side is `p_side`, or null if there
## is none. Subclasses wrap this in a typed lookup (e.g.
## Hand.get_player_hand()). Static functions have no node to call get_tree()
## on, so this uses the running SceneTree.
static func find(type: Script, p_side: Side.Type) -> SideNode:
	var tree := Engine.get_main_loop() as SceneTree
	for node in tree.get_nodes_in_group(GROUP):
		var side_node := node as SideNode
		if side_node != null and side_node.side == p_side and is_instance_of(side_node, type):
			return side_node
	return null
