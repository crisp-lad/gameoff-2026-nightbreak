## Opens the pause menu (PauseMenu) when pressed, or when Escape is pressed
## on the board. It sits in the HUD's top-left corner, across from the fight
## counter (RunCounter). Its look and phone size come from HudButton.
##
## Once the game is over it is disabled, Escape included: the game over
## dialog moves the run on from there, and the menu closes with the game
## (PauseMenu).
class_name PauseButton extends HudButton

## Set in the scene.
@export var menu : PauseMenu

func _ready() -> void:
	super()
	# So a key press meant for the game never opens the menu.
	focus_mode = Control.FOCUS_NONE
	pressed.connect(menu.open)
	EventBus.game_ended.connect(func(_result: GameResult.Type) -> void: disabled = true)

# Unhandled, so Escape only opens the menu when no window (a dialog, the card
# viewer) took it first. While the menu is open the tree is paused and this
# button doesn't get input: Escape closes the menu itself (AcceptDialog).
func _unhandled_input(event: InputEvent) -> void:
	if not disabled and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		menu.open()
