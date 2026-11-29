extends Node

## Autoload: stops the player from moving a dialog by dragging its title bar.
## Godot lets the player drag any embedded window, and has no setting to turn
## that off, so this gives every window added to the tree (every dialog, with
## or without a script of its own) an internal Lock child that undoes the move.

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	var window := node as Window
	if window != null:
		# Internal, so the dialog's own scripts, the tests and the game
		# driver never see it among its children. Deferred: a window added
		# with its scene is still busy setting up its children and refuses
		# a new one, and no drag can start before the next frame anyway.
		window.add_child.call_deferred(Lock.new(), false, Node.INTERNAL_MODE_BACK)

## Keeps its parent window where the game last put it.
##
## A drag tells the window's children NOTIFICATION_WM_POSITION_CHANGED, at
## once, during the input event; a move from code (popup_centered(), or
## setting `position`) doesn't. So each frame the Lock remembers the window's
## position, which is then always one the game chose, and puts the window
## back there on every drag move, before it is drawn. It runs while the game
## is paused too, for the pause menu's dialogs.
class Lock extends Node:
	var _home : Vector2i

	func _ready() -> void:
		process_mode = PROCESS_MODE_ALWAYS
		_home = _window().position

	func _process(_delta: float) -> void:
		_home = _window().position

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_POSITION_CHANGED:
			_window().position = _home

	func _window() -> Window:
		return get_parent() as Window
