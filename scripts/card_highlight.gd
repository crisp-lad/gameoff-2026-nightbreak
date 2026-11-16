## The highlight of its card (Card.highlight_shifts, Card.highlight_now): a
## border in each highlighted shift's color (Shift.COLORS) inside the card's
## edge, nested if there are both, and a glow outside it that pulses while
## Card.highlight_now is set. Drawn by its own shader (card_highlight.gdshader)
## on a quad covering the card and its glow, which CardMotion moves with the
## card (card_projection.gdshaderinc). It shows with animations off too,
## since it tells the player which cards a dragged card would change.
##
## A child of Card (card.tscn) covering it, first among its children so it
## draws over the card's background and under its face.
class_name CardHighlight extends Control

## The shader that draws the borders and the glow.
const SHADER : Shader = preload("res://resources/shaders/card_highlight.gdshader")
## How far the glow reaches outside the card (the shader's `glow_width`).
const GLOW_WIDTH := 12.0

@onready var _card := get_parent() as Card

# --- Lifecycle ---

func _ready() -> void:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	shader_material.set_shader_parameter(&"glow_width", GLOW_WIDTH)
	material = shader_material
	update_highlight()

# --- Highlight ---

## Shows the card's highlight, or removes it. Card calls it whenever
## Card.highlight_shifts or Card.highlight_now changes.
func update_highlight() -> void:
	var borders := PackedColorArray()
	borders.resize(Shift.Type.size())
	borders.fill(Color.TRANSPARENT)
	for i in _card.highlight_shifts.size():
		borders[i] = Shift.COLORS[_card.highlight_shifts[i]]
	var shader_material := material as ShaderMaterial
	shader_material.set_shader_parameter(&"card_size", size)
	shader_material.set_shader_parameter(&"highlight_borders", borders)
	shader_material.set_shader_parameter(&"glow", 1.0 if _card.highlight_now else 0.0)
	queue_redraw()

## True while the card has a border or a glow.
func is_shown() -> bool:
	return not _card.highlight_shifts.is_empty() or _card.highlight_now

# The quad the shader draws on: the card grown by GLOW_WIDTH on every side.
# Nothing without a highlight.
func _draw() -> void:
	if is_shown():
		draw_rect(Rect2(-Vector2.ONE * GLOW_WIDTH, size + Vector2.ONE * GLOW_WIDTH * 2.0), Color.WHITE)
