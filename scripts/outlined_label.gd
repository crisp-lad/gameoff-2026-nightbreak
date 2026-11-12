## A label drawn over the board: white text with a black outline so it stays
## readable on any background, ignoring the mouse so it never blocks the
## cards under it. Used for counts and damage numbers.
class_name OutlinedLabel extends Label

const OUTLINE_SIZE := 8

func _init(font_size: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override(&"font_size", font_size)
	add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
