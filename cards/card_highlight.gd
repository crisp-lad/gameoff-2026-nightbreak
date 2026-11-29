## The highlight of its card (Card.highlight_shifts, Card.highlight_now,
## Card.glow_color): a border in each highlighted shift's color (Shift.COLORS)
## inside the card's edge, nested if there are both, and a glow outside it
## that pulses, white while Card.highlight_now is set, or else in
## Card.glow_color. Drawn by its own shader (card_highlight.gdshader)
## on a quad covering the card and its glow, which CardMotion moves with the
## card (card_projection.gdshaderinc). It shows with animations off too,
## since it tells the player which cards a dragged card would change.
##
## It also flashes when the card's ability triggers on a shift (flash()): a
## wider glow and a wash over the card in the shift's color, fading out over
## FLASH_DURATION, over whatever else it shows, with Audio's TRIGGER_CUE as
## it starts (so cards cued one after the other click one after the other).
## Unlike the rest it is only an animation, so it doesn't play with
## animations off.
##
## A child of Card (card.tscn) covering it, right after its Art so it draws
## over the card's background and art and under its face.
class_name CardHighlight extends Control

## The shader that draws the borders and the glow.
const SHADER : Shader = preload("res://cards/shaders/card_highlight.gdshader")
## How far the glow reaches outside the card (the shader's `glow_width`).
const GLOW_WIDTH := 14.0
## The glow's color while Card.highlight_now is set.
const HIGHLIGHT_GLOW_COLOR := Color.WHITE
## How far a flash's glow reaches outside the card (the shader's
## `flash_width`), how strongly it washes over the card at its brightest (the
## shader's `flash_fill`), and how long it takes to fade out (flash()).
const FLASH_WIDTH := 33.0
const FLASH_FILL := 0.35
const FLASH_DURATION := 0.45

# How bright the flash is, 1 when it starts to 0 when it has faded
# (flash()). Only the flash that started last changes it: each flash has an
# id (_flash_count when it was asked for), and _flash_id is the one showing.
var _flash := 0.0
var _flash_count := 0
var _flash_id := 0

@onready var _card := get_parent() as Card

# --- Lifecycle ---

func _ready() -> void:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	shader_material.set_shader_parameter(&"glow_width", GLOW_WIDTH)
	shader_material.set_shader_parameter(&"flash_width", FLASH_WIDTH)
	shader_material.set_shader_parameter(&"flash_fill", FLASH_FILL)
	material = shader_material
	update_highlight()

# --- Highlight ---

## Shows the card's highlight, or removes it. Card calls it whenever
## Card.highlight_shifts, Card.highlight_now or Card.glow_color changes.
func update_highlight() -> void:
	var borders := PackedColorArray()
	borders.resize(Shift.Type.size())
	borders.fill(Color.TRANSPARENT)
	for i in _card.highlight_shifts.size():
		borders[i] = Shift.COLORS[_card.highlight_shifts[i]]
	var shader_material := material as ShaderMaterial
	shader_material.set_shader_parameter(&"card_size", size)
	shader_material.set_shader_parameter(&"highlight_borders", borders)
	shader_material.set_shader_parameter(&"glow", 1.0 if _has_glow() else 0.0)
	shader_material.set_shader_parameter(&"glow_color",
			HIGHLIGHT_GLOW_COLOR if _card.highlight_now else _card.glow_color)
	queue_redraw()

## True while the card has a border, a glow or a flash.
func is_shown() -> bool:
	return not _card.highlight_shifts.is_empty() or _has_glow() or is_flashing()

func _has_glow() -> bool:
	return _card.highlight_now or _card.glow_color.a > 0.0

# The quad the shader draws on: the card grown by GLOW_WIDTH on every side,
# or FLASH_WIDTH while it flashes. Nothing without a highlight.
func _draw() -> void:
	if is_shown():
		var width := FLASH_WIDTH if is_flashing() else GLOW_WIDTH
		draw_rect(Rect2(-Vector2.ONE * width, size + Vector2.ONE * width * 2.0), Color.WHITE)

# --- Flash ---

## Flashes the card in `color` after `delay` seconds, then fades the flash
## out over FLASH_DURATION. A flash that starts while one is still fading
## takes over from it. Nothing with animations off.
func flash(color: Color, delay: float) -> void:
	if not Animations.enabled:
		return
	_flash_count += 1
	var id := _flash_count
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_start_flash.bind(id, color))
	tween.tween_method(_fade_flash.bind(id), 1.0, 0.0, FLASH_DURATION) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## True while a flash shows (flash()).
func is_flashing() -> bool:
	return _flash > 0.0

func _start_flash(id: int, color: Color) -> void:
	_flash_id = id
	Audio.play_sfx(Audio.Sfx.TRIGGER_CUE)
	(material as ShaderMaterial).set_shader_parameter(&"flash_color", color)

# Sets the brightness of flash `id`, if it is the one showing. The quad grows
# to FLASH_WIDTH while it flashes (_draw()).
func _fade_flash(value: float, id: int) -> void:
	if id != _flash_id:
		return
	var was_flashing := is_flashing()
	_flash = value
	(material as ShaderMaterial).set_shader_parameter(&"flash", value)
	if is_flashing() != was_flashing:
		queue_redraw()
