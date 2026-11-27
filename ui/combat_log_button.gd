## Opens the combat log (CombatLogDialog) when pressed. It sits in the
## bottom-left corner, left of the hand. Its look and phone size come from
## HudButton.
class_name CombatLogButton extends HudButton

## Set in the scene.
@export var dialog : CombatLogDialog

func _ready() -> void:
	super()
	# So a key press meant for the game never reopens the log.
	focus_mode = Control.FOCUS_NONE
	pressed.connect(dialog.open)
