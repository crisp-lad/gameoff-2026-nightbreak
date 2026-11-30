## The game area's background: a grass field (its material's shader, e.g.
## grass_sketch.gdshader) colored with `base_color`, tinted towards the current
## shift's color (Shift.COLORS), and lit by god rays from the shift's light:
## the sun's warm shafts by day, the moon's fainter, bluer ones by night
## (LIGHT_COLORS, LIGHT_STRENGTHS). The light sits off screen opposite the way
## card shadows fall (Shift.SHADOW_DIRECTIONS, CardMotion), so the two agree,
## and on a shift it fades to the new shift's color and strength, moving to
## its place if that differs, as the tint fades. The shader reads the tint as
## the drawn rect's COLOR, so the grass fades with the shift like a plain
## color would; the light goes in its light_* uniforms (grass.gdshaderinc). Shows
## `base_color` and no light until the starting shift is announced. Lives in
## the shift token scene's Underlay layer, so it draws below the board and the
## rays never wash over a card. Its material is grass_sketch_material.tres
## (pencil sketch), which ShaderWarmup also draws on the main menu;
## grass_material.tres (blades) and grass_highlighter_material.tres (marker
## strokes) are variants that can replace it. The game scene has one
## background, so it sets the light on that shared material. Its GrassPush
## child pushes the blades aside around the cards and the held cursor.
##
## On a phone (MobileUi) the grass, its light and its pushing are too heavy
## for the browser, so it drops its material and draws the plain tinted color:
## no blades, no god rays, and GrassPush stays still.
class_name ShiftBackground extends ShiftTint

## The light's color in each shift.
const LIGHT_COLORS : Dictionary[Shift.Type, Color] = {
	Shift.Type.DAY: Color(1.0, 0.86, 0.55),
	Shift.Type.NIGHT: Color(0.6, 0.72, 1.0),
}
## How bright the light's rays are in each shift, 0 to 1.
const LIGHT_STRENGTHS : Dictionary[Shift.Type, float] = {
	Shift.Type.DAY: 0.05,
	Shift.Type.NIGHT: 0.05,
}
## Pixels from the screen's centre to the light, off screen.
const LIGHT_DISTANCE := 1400.0

## The grass without any tint.
@export var base_color := Color(0.25, 0.36, 0.2)
## How far the background moves towards the shift's color, 0 to 1.
@export_range(0.0, 1.0) var tint : float = 0.3

# The light, tweened with the tint: its color, with its strength as alpha,
# and where it shines from.
var _light := Color.TRANSPARENT:
	set(value):
		_light = value
		set_shader_parameter(&"light_color", Color(_light, 1.0))
		set_shader_parameter(&"light_strength", _light.a)
var _light_source := Vector2.ZERO:
	set(value):
		_light_source = value
		set_shader_parameter(&"light_source", _light_source)

func _ready() -> void:
	super()
	if MobileUi.enabled:
		material = null
	_color = base_color
	_light = Color.TRANSPARENT
	_light_source = light_source(Shift.Type.DAY)

func _shift_color(shift: Shift.Type) -> Color:
	return base_color.lerp(Shift.COLORS[shift], tint)

## Where the light shines from in `shift`, in the background's pixels.
func light_source(shift: Shift.Type) -> Vector2:
	return size / 2.0 - Shift.SHADOW_DIRECTIONS[shift] * LIGHT_DISTANCE

# The light moves with the tint, in the same tween. The starting shift's light
# only fades in, where it is.
func _on_shifted(shift: Shift.Type) -> void:
	if _light.a <= 0.0:
		_light_source = light_source(shift)
	super(shift)
	var duration := Animations.duration(fade_duration)
	_tween.parallel().tween_property(self, ^"_light",
			Color(LIGHT_COLORS[shift], LIGHT_STRENGTHS[shift]), duration)
	_tween.parallel().tween_property(self, ^"_light_source", light_source(shift), duration)

## Sets `parameter` of the grass shader, on the background's material (the
## light, and GrassPush's pushers).
func set_shader_parameter(parameter: StringName, value: Variant) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter(parameter, value)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _color)
