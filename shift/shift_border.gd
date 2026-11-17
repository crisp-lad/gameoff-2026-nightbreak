## A soft glow along the edges of the screen in the current shift's color
## (Shift.COLORS), fading out towards the middle. Transparent until the
## starting shift is announced. Lives in the shift token scene's Overlay layer,
## so it draws above the board.
class_name ShiftBorder extends ShiftTint

## How far the glow reaches in from each edge.
@export var width : float = 48.0
## Opacity of the glow at the very edge of the screen.
@export_range(0.0, 1.0) var strength : float = 0.4

func _shift_color(shift: Shift.Type) -> Color:
	return Color(Shift.COLORS[shift], strength)

# One band per edge, each a quad from the screen edge (full color) to `width`
# inside it (transparent). Their diagonal ends meet at the corners.
func _draw() -> void:
	if _color.a <= 0.0:
		return
	var clear := Color(_color, 0.0)
	var inset := Vector2.ONE * width
	var outer := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)])
	var inner := PackedVector2Array([inset, Vector2(size.x - width, width), size - inset,
			Vector2(width, size.y - width)])
	for i in outer.size():
		var j := (i + 1) % outer.size()
		draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]),
				PackedColorArray([_color, _color, clear, clear]))
