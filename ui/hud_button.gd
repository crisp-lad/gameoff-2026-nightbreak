## A button on the HUD (EndTurnButton, CombatLogButton), or over a screen
## such as the credits' Back button (Credits). Its background is
## less see-through than other buttons' (BACKGROUND_OPACITY), so it stands out
## over the board, and on a phone (MobileUi) it is larger, so it can be tapped
## (mobile_rect). A press plays the button sound (Audio.bind_button()).
class_name HudButton extends Button

## How many times more opaque the button's backgrounds are than the theme's,
## each capped at fully opaque: the default 60% becomes 90%, and the disabled
## background stays fainter than the others.
const BACKGROUND_OPACITY := 1.5
## The backgrounds made more opaque.
const STYLEBOX_NAMES : Array[StringName] = [&"normal", &"hover", &"pressed",
		&"hover_pressed", &"disabled"]

## The button's position and size on a phone (MobileUi), where it must be
## big enough to tap. Set in the scene.
@export var mobile_rect : Rect2

func _ready() -> void:
	MobileUi.place(self, mobile_rect)
	Audio.bind_button(self)
	for stylebox_name in STYLEBOX_NAMES:
		var style := get_theme_stylebox(stylebox_name).duplicate() as StyleBoxFlat
		if style == null:
			continue
		style.bg_color.a = minf(1.0, style.bg_color.a * BACKGROUND_OPACITY)
		add_theme_stylebox_override(stylebox_name, style)
