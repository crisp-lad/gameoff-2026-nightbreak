## How high its card is off the table, drawn by a shader: a hovered card
## tilts in 3D away from the mouse (the point under it pressed in) and catches
## the light, on desktop only; a picked-up card rises, drawn larger with its
## shadow further away (pick_up()), and comes back down gently (put_down()) or
## with a clunk (land()). Purely visual: nothing in the game reads it, and with
## animations off nothing moves.
##
## A child of Card (card.tscn), whose material and panel shadow it changes.
## The card's labels and icons draw with the card's material
## (use_parent_material), so they tilt and rise with it; attached cards have
## their own CardDepth. The card is drawn with the shader only while it tilts
## or is off the table, so cards resting flat draw without it.
class_name CardDepth extends Node

## The shader that tilts and lifts the card.
const SHADER : Shader = preload("res://resources/shaders/card_depth.gdshader")
## How fast, per second, the tilt eases towards the mouse, and back flat after
## the hover.
const TILT_SPEED := 12.0
## Below this tilt (0 to about 1.4) an unhovered card is flat again.
const TILT_REST := 0.01
## The shadow of a picked-up card (lift 1): further away, wider and fainter
## than the scene's shadow of a card on the table. Lifts in between blend the
## two.
const LIFTED_SHADOW_OFFSET := Vector2(14.0, 24.0)
const LIFTED_SHADOW_SIZE := 22.0
const LIFTED_SHADOW_ALPHA := 0.25
## Seconds a card takes to rise when it is picked up.
const PICK_UP_DURATION := 0.12
## A landing card (land()) falls for LAND_FALL_DURATION, speeding up, pressing
## in to LAND_DEPTH (below the table: smaller, its shadow tight), then settles
## back up in LAND_SETTLE_DURATION.
const LAND_FALL_DURATION := 0.12
const LAND_DEPTH := -0.15
const LAND_SETTLE_DURATION := 0.1

# The shader's material, made the first time it is needed.
var _material : ShaderMaterial
# Where the mouse is on the card while it tilts, -1 to 1 on each axis (the
# shader's `tilt`), eased towards the mouse while it is hovered (_hovered) and
# back to zero after. _tilting is true from the hover until it is flat again.
var _tilt := Vector2.ZERO
var _hovered := false
var _tilting := false
# How high the card is off the table: 0 resting, 1 picked up, below 0 while it
# presses in landing (land()). Changed only by _lift_tween.
var _lift := 0.0:
	set(value):
		_lift = value
		_update_shadow()
		_update_shader()
var _lift_tween : Tween
# The card's own panel stylebox (Card copies the scene's), whose shadow
# follows the lift, and that shadow on the table (lift 0).
var _style : StyleBoxFlat
var _rest_shadow_offset := Vector2.ZERO
var _rest_shadow_size := 0
var _rest_shadow_alpha := 0.0

@onready var _card := get_parent() as Card

# --- Lifecycle ---

func _ready() -> void:
	set_process(false)
	# The card sets up its stylebox in its own _ready, which runs after this
	# one.
	_card.ready.connect(_on_card_ready)

func _on_card_ready() -> void:
	_style = _card.get_theme_stylebox(&"panel") as StyleBoxFlat
	_rest_shadow_offset = _style.shadow_offset
	_rest_shadow_size = _style.shadow_size
	_rest_shadow_alpha = _style.shadow_color.a
	_card.hover_started.connect(_start_tilt.bind(true))
	_card.hover_ended.connect(_start_tilt.bind(false))
	for child in _card.get_children():
		var item := child as CanvasItem
		if item != null and not item is Card:
			item.use_parent_material = true

# Only runs while the card is drawn with the shader.
func _process(delta: float) -> void:
	if _tilting:
		_update_tilt(delta)
	_update_shader_parameters()

# Moving to another zone may not end the hover, and the card lands elsewhere:
# it starts flat. Its lift is left to whoever lifted it (Hand).
func _exit_tree() -> void:
	_hovered = false
	_stop_tilt()

# --- Lift ---

## Lifts the card off the table: it rises over PICK_UP_DURATION.
func pick_up() -> void:
	var tween := _tween_lift()
	if tween != null:
		tween.tween_property(self, ^"_lift", 1.0, PICK_UP_DURATION).set_ease(Tween.EASE_OUT)

## Lowers the card back onto the table gently over `seconds`.
func put_down(seconds: float) -> void:
	var tween := _tween_lift()
	if tween != null:
		tween.tween_property(self, ^"_lift", 0.0, seconds).set_ease(Tween.EASE_OUT)

## Drops the card onto the table with a clunk (LAND_*).
func land() -> void:
	var tween := _tween_lift()
	if tween == null:
		return
	tween.tween_property(self, ^"_lift", LAND_DEPTH, LAND_FALL_DURATION).set_ease(Tween.EASE_IN)
	tween.tween_property(self, ^"_lift", 0.0, LAND_SETTLE_DURATION).set_ease(Tween.EASE_OUT)

## How high the card is off the table: 0 resting, 1 picked up.
func get_lift() -> float:
	return _lift

# Replaces the running lift change with a new tween, or returns null with
# animations off, when the card stays on the table.
func _tween_lift() -> Tween:
	if _lift_tween != null:
		_lift_tween.kill()
	_lift_tween = create_tween().set_trans(Tween.TRANS_QUAD) if Animations.enabled else null
	return _lift_tween

func _update_shadow() -> void:
	_style.shadow_offset = _rest_shadow_offset.lerp(LIFTED_SHADOW_OFFSET, _lift)
	_style.shadow_size = maxi(roundi(lerpf(_rest_shadow_size, LIFTED_SHADOW_SIZE, _lift)), 0)
	_style.shadow_color.a = lerpf(_rest_shadow_alpha, LIFTED_SHADOW_ALPHA, _lift)

# --- Tilt ---

# Starts tilting the card towards the mouse when it is hovered, or easing it
# back flat when the hover ends. Not on a phone, where a tap is a hover, nor
# while animations are off.
func _start_tilt(hovered: bool) -> void:
	_hovered = hovered
	if not hovered or MobileUi.enabled or not Animations.enabled:
		return
	_tilting = true
	_update_shader()

func _update_tilt(delta: float) -> void:
	var target := Vector2.ZERO
	if _hovered:
		target = (_card.get_local_mouse_position() / _card.size * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	_tilt = _tilt.lerp(target, minf(delta * TILT_SPEED, 1.0))
	if not _hovered and _tilt.length() < TILT_REST:
		_stop_tilt()

func _stop_tilt() -> void:
	_tilt = Vector2.ZERO
	_tilting = false
	_update_shader()

# --- Shader ---

# Draws the card with the shader while it tilts or is off the table, and
# without it otherwise.
func _update_shader() -> void:
	var active := _tilting or _lift != 0.0
	if active and _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"card_size", _card.size)
	_card.material = _material if active else null
	if active:
		# Before the first frame drawn with the shader.
		_update_shader_parameters()
	set_process(active)

# The card may move, so its transform is passed again every frame.
func _update_shader_parameters() -> void:
	var xform := _card.get_global_transform()
	_material.set_shader_parameter(&"card_origin", xform.origin)
	_material.set_shader_parameter(&"card_x", xform.x)
	_material.set_shader_parameter(&"card_y", xform.y)
	_material.set_shader_parameter(&"tilt", _tilt)
	_material.set_shader_parameter(&"lift", _lift)
