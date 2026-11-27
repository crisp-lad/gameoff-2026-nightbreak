## Whether the game runs on a phone's web browser, where the UI is made larger
## so it can be read and tapped: the 1920x1080 viewport shows at about a third
## of its size there, and touch arrives as emulated mouse clicks. Elsewhere
## the game uses Godot's regular controls.
##
## The phone theme (THEME_PATH) is merged into Godot's default theme by
## apply_theme(), not set as the project theme, so desktop keeps the default
## look. Nodes whose size isn't set by the theme (HudButton, CardViewer,
## GameOverDialog's rewards and deck, Hand's count, OptionsDialog's sliders)
## check `enabled` when they are set up.
class_name MobileUi extends RefCounted

const THEME_PATH := "res://ui/mobile_ui_theme.tres"

## True on a phone's web browser. Tests and the game driver may set it before
## building nodes; GameTest puts it back after each test.
static var enabled := is_mobile_web()

static var _theme_applied := false

## True if the game runs in a web browser on Android or iOS.
static func is_mobile_web() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios")

## Merges the phone theme into the default theme while `enabled`. Only the
## first call does it: it lasts until the game quits, so call it before the
## first UI node is set up (each scene that can come first does, on
## creation: the main menu, the game and the credits).
static func apply_theme() -> void:
	if not enabled or _theme_applied:
		return
	_theme_applied = true
	ThemeDB.get_default_theme().merge_with(load(THEME_PATH) as Theme)

## Moves and sizes `control` to `rect` while `enabled`, e.g. a button's
## phone rect (HudButton.mobile_rect), big enough to tap.
static func place(control: Control, rect: Rect2) -> void:
	if enabled:
		control.position = rect.position
		control.size = rect.size
