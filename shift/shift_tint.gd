## Base for full-screen effects colored by the current shift (ShiftBorder,
## ShiftBackground). Covers the whole viewport, ignores the mouse, and on every
## EventBus.shifted fades `_color` to `_shift_color()` and redraws. Subclasses
## draw `_color` in `_draw()`. Put it in a CanvasLayer so it stays on screen
## wherever its scene is placed.
@abstract class_name ShiftTint extends Control

## Seconds the color takes to change on a shift.
@export var fade_duration : float = 0.6

# Tweened from one shift's color to the next.
var _color := Color.TRANSPARENT:
	set(value):
		_color = value
		queue_redraw()
var _tween : Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Stretched over the screen: its parent is a CanvasLayer, not a Control,
	# so the anchors are relative to the viewport, and the layer ignores the
	# position of the node holding it.
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	EventBus.shifted.connect(_on_shifted)

## The color to show in `shift`.
@abstract func _shift_color(shift: Shift.Type) -> Color

func _on_shifted(shift: Shift.Type) -> void:
	# A new shift (e.g. chained by ShiftAbility) takes over from a running fade.
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_color", _shift_color(shift), Animations.duration(fade_duration))
