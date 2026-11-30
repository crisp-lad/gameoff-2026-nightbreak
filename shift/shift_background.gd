## The game area's background: a grass field (its material's shader, e.g.
## grass_blades.gdshader) colored with `base_color`, tinted towards the current
## shift's color (Shift.COLORS). The shader reads that color as the drawn rect's
## COLOR, so the grass fades with the shift like a plain color would. Shows
## `base_color` until the starting shift is announced. Lives in the shift token
## scene's Underlay layer, so it draws below the board. Its material is
## grass_material.tres, which ShaderWarmup also draws on the main menu;
## grass_highlighter_material.tres (marker strokes) and
## grass_sketch_material.tres (pencil sketch) are hand-drawn variants that can
## replace it.
class_name ShiftBackground extends ShiftTint

## The grass without any tint.
@export var base_color := Color(0.25, 0.36, 0.2)
## How far the background moves towards the shift's color, 0 to 1.
@export_range(0.0, 1.0) var tint : float = 0.3

func _ready() -> void:
	super()
	_color = base_color

func _shift_color(shift: Shift.Type) -> Color:
	return base_color.lerp(Shift.COLORS[shift], tint)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _color)
