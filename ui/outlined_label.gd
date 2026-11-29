## A label drawn over the board: white text with a black outline so it stays
## readable on any background, ignoring the mouse so it never blocks the
## cards under it, at one of UiTheme's text sizes (`step`). Used for counts
## and damage numbers. Made in code with its size, or added in a scene (the
## deck's hand count, Deck), where it takes the body size.
class_name OutlinedLabel extends Label

const OUTLINE_SIZE := 8

func _init(step: UiTheme.FontSize = UiTheme.FontSize.BODY) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override(&"font_size", UiTheme.font_size(step))
	add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
