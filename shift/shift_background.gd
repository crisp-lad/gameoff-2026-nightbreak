## The game area's background: `base_color`, tinted slightly towards the
## current shift's color (Shift.COLORS). Shows `base_color` until the starting
## shift is announced. Lives in the shift token scene's Underlay layer, so it
## draws below the board.
class_name ShiftBackground extends ShiftTint

## The background without any tint (Godot's default clear color).
@export var base_color := Color(0.3, 0.3, 0.3)
## How far the background moves towards the shift's color, 0 to 1.
@export_range(0.0, 1.0) var tint : float = 0.15

func _ready() -> void:
	super()
	_color = base_color

func _shift_color(shift: Shift.Type) -> Color:
	return base_color.lerp(Shift.COLORS[shift], tint)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _color)
