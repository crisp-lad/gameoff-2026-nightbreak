## Whether the game runs on a phone's web browser, where the UI is made larger
## so it can be read and tapped: the 1920x1080 viewport shows at about a third
## of its size there, and touch arrives as emulated mouse clicks. Elsewhere
## the game uses Godot's regular controls.
##
## UiTheme.apply() merges the phone theme and text sizes while `enabled`.
## Nodes whose size isn't set by the theme (HudButton, CardViewer,
## GameOverDialog's rewards and deck, OptionsDialog's sliders, and the labels
## sized by UiTheme.font_size()) check `enabled` when they are set up.
class_name MobileUi extends RefCounted

## True on a phone's web browser. Tests and the game driver may set it before
## building nodes; GameTest puts it back after each test.
static var enabled := is_mobile_web()

## True if the game runs in a web browser on Android or iOS.
static func is_mobile_web() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios")

## Moves and sizes `control` to `rect` while `enabled`, e.g. a button's
## phone rect (HudButton.mobile_rect), big enough to tap.
static func place(control: Control, rect: Rect2) -> void:
	if enabled:
		control.position = rect.position
		control.size = rect.size
