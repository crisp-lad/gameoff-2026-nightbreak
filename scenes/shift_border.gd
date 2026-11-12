## A soft glow along the edges of the screen in the current shift's color
## (Shift.COLORS), fading out towards the middle. It fades to the new color on
## every EventBus.shifted. Covers the whole viewport, drawn above the board,
## but ignores the mouse.
class_name ShiftBorder extends Control

## How far the glow reaches in from each edge.
@export var width : float = 48.0
## Opacity of the glow at the very edge of the screen.
@export_range(0.0, 1.0) var strength : float = 0.4
## Seconds the glow takes to change color on a shift.
@export var fade_duration : float = 0.6

# The color at the edge, tweened from one shift's color to the next.
# Transparent until the starting shift is announced.
var _color := Color.TRANSPARENT:
	set(value):
		_color = value
		queue_redraw()
var _tween : Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Covers the screen wherever it sits in the tree: top_level drops the
	# parent's transform (the ShiftToken's position), so its own position is
	# on screen. The parent is a Node2D, so anchors can't stretch it; the
	# viewport size is the base resolution (stretch mode canvas_items).
	top_level = true
	position = Vector2.ZERO
	size = get_viewport_rect().size
	EventBus.shifted.connect(_on_shifted)

func _on_shifted(shift: Shift.Type) -> void:
	var target : Color = Shift.COLORS[shift]
	target.a = strength
	# A new shift (e.g. chained by ShiftAbility) takes over from a running fade.
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_color", target, fade_duration)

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
