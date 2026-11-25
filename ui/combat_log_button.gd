## Opens the combat log (CombatLogDialog) when pressed. It sits in the
## bottom-left corner, left of the hand. On a phone (MobileUi) it is larger,
## so it can be tapped.
class_name CombatLogButton extends Button

## Set in the scene.
@export var dialog : CombatLogDialog
## The button's position and size on a phone (MobileUi), where it must be
## big enough to tap. Set in the scene.
@export var mobile_rect : Rect2

func _ready() -> void:
	MobileUi.place(self, mobile_rect)
	# So a key press meant for the game never reopens the log.
	focus_mode = Control.FOCUS_NONE
	pressed.connect(dialog.open)
