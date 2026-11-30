## How its card moves, drawn by a shader that never changes the card's real
## position: a hovered card tilts in 3D away from the mouse (the point under
## it pressed in) and catches the light, on desktop only; a picked-up card
## rises, drawn larger with its shadow further away, tilts with how it is
## dragged (pick_up()) and comes back down gently (put_down()); a card played
## flies from where it was dropped to its place and lands with a clunk
## (land_from()). Purely visual: nothing in the game reads it, and with
## animations off nothing moves.
##
## The card's shadow falls away from the shift's light
## (Shift.SHADOW_DIRECTIONS): short and dark by day, longer, softer and bluer
## by night, changing over on a shift (SHIFT_SHADOW_DURATION). A card starts
## with the current shift's shadow, or the day's where there is no shift token
## (the menu's screens). It listens to EventBus.shifted itself, which game
## logic on a card never does (PlayArea applies shifts in a fixed order):
## the order doesn't matter for a shadow.
##
## A child of Card (card.tscn), whose material and panel shadow it changes.
## The card's face (CardFace, its labels and icons) draws with the card's
## material (use_parent_material), so it tilts and rises with it; attached
## cards have their own CardMotion. The card is drawn with the shader only
## while it tilts, is off the table or flies, so cards resting flat draw
## without it. Its art has its own copy of the shader, which also tints it
## (CardFace), so it draws with it at rest too: CardMotion passes it every
## parameter it gives the card's, and with the card flat they move nothing.
## The card's highlight (CardHighlight) has its own shader, which moves with
## the card's (card_projection.gdshaderinc): CardMotion passes it the same
## tilt, lift and flight. Nothing on the card may clip (clip_contents, on by
## default for a RichTextLabel such as the ability text): the clip stays on
## the item's unmoved rect, so it would cut off what the shader draws larger
## or tilted.
##
## A torn card (tear(), a copy of the monster's defeated card, MonsterDefeat)
## draws only one of its pieces (card_tear.gdshaderinc), always with the
## shader, which follows the card wherever it flies.
##
## Every CardMotion in the tree is in GROUP, so the grass background
## (GrassPush) can find the cards and push its blades away from where each is
## drawn (get_drawn_rect()).
class_name CardMotion extends Node

## The group every CardMotion in the tree is in.
const GROUP := &"card_motion"
## The shader that tilts and lifts the card.
const SHADER : Shader = preload("res://cards/shaders/card_motion.gdshader")
## How fast, per second, the tilt eases towards the mouse, and back flat after
## the hover.
const TILT_SPEED := 12.0
## The most the card turns, in radians, at full tilt (the shader's
## `max_angle`): more while it is dragged, as a flick should read clearly, and
## less while it rests or is hovered. It eases between the two at TILT_SPEED.
const MAX_TILT := 0.14
const MAX_DRAG_TILT := 0.22
## Below this tilt (0 to about 1.4) an unhovered card is flat again.
const TILT_REST := 0.01
## A dragged card tilts with how it moves, leaning into it: the edge it moves
## towards dips and the other rises, fully at DRAG_TILT_SPEED pixels per
## second. The tilt follows like a spring
## (DRAG_TILT_STIFFNESS, DRAG_TILT_DAMPING), so it leans in when the card is
## whipped around and wobbles back flat when it stops.
const DRAG_TILT_SPEED := 1800.0
const DRAG_TILT_STIFFNESS := 150.0
const DRAG_TILT_DAMPING := 12.0
## How quickly, per second, the measured drag speed follows the card. It
## smooths over frames where the mouse didn't move.
const DRAG_SPEED_SMOOTHING := 15.0
## The longest frame the spring steps through at once, so a slow frame can't
## throw it.
const MAX_SPRING_STEP := 0.05
## How much a card shimmers for its rarity (the shader's `shine`, times its
## shine_strength): rarer cards shine brighter, common ones not at all. A
## face-down card doesn't shimmer, which would give its rarity away.
const RARITY_SHINE : Dictionary[CardData.Rarity, float] = {
	CardData.Rarity.COMMON: 0.0,
	CardData.Rarity.UNCOMMON: 0.35,
	CardData.Rarity.RARE: 0.65,
	CardData.Rarity.LEGENDARY: 1.0,
	CardData.Rarity.BOSS: 1.3,
}
## A dragged card doesn't shimmer; once it is put down or lands, the shimmer
## fades back in at this rate per second.
const SHINE_FADE_SPEED := 4.0
## The shadow of a card resting on the table in each shift: how far it falls
## along Shift.SHADOW_DIRECTIONS, how far it blurs, and its color.
const SHADOW_LENGTHS : Dictionary[Shift.Type, float] = {
	Shift.Type.DAY: 7.0,
	Shift.Type.NIGHT: 11.0,
}
const SHADOW_SIZES : Dictionary[Shift.Type, float] = {
	Shift.Type.DAY: 9.0,
	Shift.Type.NIGHT: 14.0,
}
const SHADOW_COLORS : Dictionary[Shift.Type, Color] = {
	Shift.Type.DAY: Color(0.0, 0.0, 0.0, 0.45),
	Shift.Type.NIGHT: Color(0.0, 0.01, 0.05, 0.6),
}
## Seconds the shadow takes to change over to the new shift's.
const SHIFT_SHADOW_DURATION := 0.6
## The shadow of a picked-up card (lift 1), in either shift: further away,
## wider and fainter than a card's on the table. Lifts in between blend the
## two.
const LIFTED_SHADOW_LENGTH := 32.0
const LIFTED_SHADOW_SIZE := 26.0
const LIFTED_SHADOW_ALPHA := 0.25
## Seconds a card takes to rise when it is picked up.
const PICK_UP_DURATION := 0.12
## Seconds a card played takes to fly to its place (land_from()).
const FLY_DURATION := 0.22
## A landing card (land_from()) falls for LAND_FALL_DURATION, speeding up, pressing
## in to LAND_DEPTH (below the table: smaller, its shadow tight), then settles
## back up in LAND_SETTLE_DURATION.
const LAND_FALL_DURATION := 0.12
const LAND_DEPTH := -0.15
const LAND_SETTLE_DURATION := 0.1

## The card's highlight, drawn by its own shader, which this moves with the
## card.
@export var highlight : CardHighlight

# The shader's material, made the first time it is needed.
var _material : ShaderMaterial
# The materials of the card's items drawn with their own copy of the shader
# (the art, CardFace), which get the same parameters as _material.
var _item_materials : Array[ShaderMaterial] = []
# The point of the card pressed away from the viewer while it tilts, -1 to 1
# on each axis (the shader's `tilt`): eased towards the mouse while it is
# hovered where hovering tilts (_hovered), driven by its speed while it is
# dragged (_dragged, from pick_up() until it is put down or lands), and eased
# back to zero after. _tilting is true from then until it is flat again.
var _tilt := Vector2.ZERO
var _hovered := false
var _dragged := false
var _tilting := false
# While dragged: where the card was last frame, how fast it moves (smoothed),
# and how fast the spring moves the tilt.
var _last_position := Vector2.ZERO
var _drag_velocity := Vector2.ZERO
var _tilt_velocity := Vector2.ZERO
# How much of its rarity's shimmer the card shows, 0 to 1: 0 while dragged,
# then fading back to 1.
var _shine := 1.0
# The most the card turns now (MAX_TILT, MAX_DRAG_TILT).
var _max_tilt := MAX_TILT
# How high the card is off the table: 0 resting, 1 picked up, below 0 while it
# presses in landing (land()). Changed only by _lift_tween.
var _lift := 0.0:
	set(value):
		_lift = value
		_update_shadow()
		_update_shader()
var _lift_tween : Tween
# A card flying into play (land_from()) is drawn between where it was
# (_flight_from, global) and where it is: _flight goes from 0 there to 1
# arrived. The card's own position is already final, so layout, combat and
# clicks use it; only the drawing lags behind, and it follows the card if it
# is laid out again on the way. While flying it is drawn above everything
# (Card.MOVING_Z_INDEX), then gets its z_index back (_z_before_flight).
# _landing is true from land_from() until Card.landed.
var _flight_from := Vector2.ZERO
var _flight := 1.0:
	set(value):
		_flight = value
		_update_shader()
var _z_before_flight := 0
var _landing := false
# True once the card is torn (tear()): it draws with the shader from then on.
var _torn := false
# The card's own panel stylebox (Card copies the scene's), whose shadow
# follows the lift and the shift.
var _style : StyleBoxFlat
# Which shift's shadow the card casts: 0 the day's, 1 the night's, in between
# while it swings over (_shadow_tween).
var _night := 0.0:
	set(value):
		_night = value
		_update_shadow()
var _shadow_tween : Tween

@onready var _card := get_parent() as Card

# --- Lifecycle ---

func _ready() -> void:
	add_to_group(GROUP)
	set_process(false)
	# The card sets up its stylebox in its own _ready, which runs after this
	# one.
	_card.ready.connect(_on_card_ready)

func _on_card_ready() -> void:
	_style = _card.get_theme_stylebox(&"panel") as StyleBoxFlat
	var token := ShiftToken.get_shift_token()
	_night = 1.0 if token != null and token.is_night else 0.0
	EventBus.shifted.connect(_on_shifted)
	_card.hover_started.connect(_start_tilt.bind(true))
	_card.hover_ended.connect(_start_tilt.bind(false))
	_use_card_material(_card)

# Draws every CanvasItem under `node` with the card's material, but not the
# cards attached to it, which have their own, nor items with a material of
# their own: the highlight's shader, and the art's copy of the card's
# (_item_materials).
func _use_card_material(node: Node) -> void:
	for child in node.get_children():
		var item := child as CanvasItem
		if item == null or item is Card:
			continue
		var own_material := item.material as ShaderMaterial
		if own_material == null:
			item.use_parent_material = true
			_use_card_material(item)
		elif own_material.shader == SHADER:
			own_material.set_shader_parameter(&"card_size", _card.size)
			_item_materials.append(own_material)

# Only runs while the card is drawn with the shader.
func _process(delta: float) -> void:
	if _tilting:
		_update_tilt(delta)
	_shine = 0.0 if _dragged else move_toward(_shine, 1.0, delta * SHINE_FADE_SPEED)
	_max_tilt = lerpf(_max_tilt, MAX_DRAG_TILT if _dragged else MAX_TILT,
			minf(delta * TILT_SPEED, 1.0))
	_update_shader_parameters()

# Moving to another zone may not end the hover, and the card lands elsewhere:
# it starts flat. Its lift is left to whoever lifted it (Hand).
func _exit_tree() -> void:
	_hovered = false
	_stop_tilt()

# --- Lift ---

## Lifts the card off the table to drag it: it rises over PICK_UP_DURATION,
## and tilts with how it moves until it is put down or lands.
func pick_up() -> void:
	var tween := _tween_lift()
	if tween == null:
		return
	tween.tween_property(self, ^"_lift", 1.0, PICK_UP_DURATION).set_ease(Tween.EASE_OUT)
	_dragged = true
	_tilting = true
	_last_position = _card.global_position
	_drag_velocity = Vector2.ZERO
	_tilt_velocity = Vector2.ZERO
	_update_shader()

## Lowers the card back onto the table gently over `seconds`.
func put_down(seconds: float) -> void:
	var tween := _tween_lift()
	if tween != null:
		tween.tween_property(self, ^"_lift", 0.0, seconds).set_ease(Tween.EASE_OUT)

## Flies the card from `from` (the global top-left corner it was drawn at) to
## where it now is over FLY_DURATION, then drops it onto the table with a
## clunk (LAND_*) and emits Card.landed.
func land_from(from: Vector2) -> void:
	var tween := _tween_lift()
	if tween == null:
		return
	_landing = true
	_flight_from = from
	_z_before_flight = _card.z_index
	_card.z_index = Card.MOVING_Z_INDEX
	_flight = 0.0
	tween.tween_property(self, ^"_flight", 1.0, FLY_DURATION) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_end_flight)
	tween.tween_property(self, ^"_lift", LAND_DEPTH, LAND_FALL_DURATION).set_ease(Tween.EASE_IN)
	tween.tween_property(self, ^"_lift", 0.0, LAND_SETTLE_DURATION).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_end_landing)

## True from land_from() until the card has landed (Card.landed).
func is_landing() -> bool:
	return _landing

## How high the card is off the table: 0 resting, 1 picked up.
func get_lift() -> float:
	return _lift

# Replaces the running lift change with a new tween, or returns null with
# animations off, when the card stays on the table. Ends a drag (pick_up()
# starts one again). A flight cut short ends where the card is, and its
# landing counts as done.
func _tween_lift() -> Tween:
	_dragged = false
	if _lift_tween != null:
		_lift_tween.kill()
	if _flight < 1.0:
		_end_flight()
	if _landing:
		_end_landing()
	_lift_tween = create_tween().set_trans(Tween.TRANS_QUAD) if Animations.enabled else null
	return _lift_tween

func _end_flight() -> void:
	_flight = 1.0
	_card.z_index = _z_before_flight

func _end_landing() -> void:
	_landing = false
	_card.landed.emit()

# --- Shadow ---

# The shadow on the table for the shift (_night), then lifted (_lift): a lift
# below 0 (landing) draws it tighter than on the table.
func _update_shadow() -> void:
	var day := Shift.Type.DAY
	var night := Shift.Type.NIGHT
	var direction := Shift.SHADOW_DIRECTIONS[day].lerp(Shift.SHADOW_DIRECTIONS[night], _night).normalized()
	var length := lerpf(SHADOW_LENGTHS[day], SHADOW_LENGTHS[night], _night)
	var blur := lerpf(SHADOW_SIZES[day], SHADOW_SIZES[night], _night)
	var color := SHADOW_COLORS[day].lerp(SHADOW_COLORS[night], _night)
	_style.shadow_offset = direction * lerpf(length, LIFTED_SHADOW_LENGTH, _lift)
	_style.shadow_size = maxi(roundi(lerpf(blur, LIFTED_SHADOW_SIZE, _lift)), 0)
	_style.shadow_color = Color(color, lerpf(color.a, LIFTED_SHADOW_ALPHA, _lift))

# Swings the shadow over to the new shift's, at once while animations are off
# or the card is out of the tree (in a pile), where it can't run a tween.
func _on_shifted(shift: Shift.Type) -> void:
	var target := 1.0 if shift == Shift.Type.NIGHT else 0.0
	if _shadow_tween != null:
		_shadow_tween.kill()
	if not Animations.enabled or not is_inside_tree():
		_night = target
		return
	_shadow_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_shadow_tween.tween_property(self, ^"_night", target, SHIFT_SHADOW_DURATION)

# --- Tilt ---

# Starts tilting the card towards the mouse when it is hovered, or easing it
# back flat when the hover ends. Not on a phone, where a tap is a hover, nor
# while animations are off.
func _start_tilt(hovered: bool) -> void:
	_hovered = hovered and not MobileUi.enabled and Animations.enabled
	if _hovered:
		_tilting = true
		_update_shader()

func _update_tilt(delta: float) -> void:
	if _dragged:
		_update_drag_tilt(delta)
		return
	var target := Vector2.ZERO
	if _hovered:
		target = (_card.get_local_mouse_position() / _card.size * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	_tilt = _tilt.lerp(target, minf(delta * TILT_SPEED, 1.0))
	if not _hovered and _tilt.length() < TILT_REST:
		_stop_tilt()

# Springs the tilt towards the card's speed: the edge it moves towards is
# pressed in.
func _update_drag_tilt(delta: float) -> void:
	if delta <= 0.0:
		return
	var position := _card.global_position
	_drag_velocity = _drag_velocity.lerp((position - _last_position) / delta,
			minf(delta * DRAG_SPEED_SMOOTHING, 1.0))
	_last_position = position
	var target := (_drag_velocity / DRAG_TILT_SPEED).clampf(-1.0, 1.0)
	var step := minf(delta, MAX_SPRING_STEP)
	_tilt_velocity += ((target - _tilt) * DRAG_TILT_STIFFNESS - _tilt_velocity * DRAG_TILT_DAMPING) * step
	_tilt += _tilt_velocity * step

## Where the card is pressed away from the viewer, -1 to 1 on each axis: (1, 0)
## is its right edge. Zero while it lies flat.
func get_tilt() -> Vector2:
	return _tilt

func _stop_tilt() -> void:
	_tilt = Vector2.ZERO
	_tilt_velocity = Vector2.ZERO
	_tilting = false
	_update_shader()

# --- Shader ---

## Draws only piece `piece` (counted along each row from the top left) of
## the `grid` (columns, rows) of pieces the card is torn into, along lines
## that `seed` shapes, from now on: copies of one card given the same seed
## and grid fit together (MonsterDefeat). Call it once the card is in the
## tree.
func tear(piece: int, grid: Vector2i, seed: float) -> void:
	_torn = true
	_update_shader()
	for shader_material in _get_materials():
		shader_material.set_shader_parameter(&"tear_piece", piece)
		shader_material.set_shader_parameter(&"tear_columns", grid.x)
		shader_material.set_shader_parameter(&"tear_rows", grid.y)
		shader_material.set_shader_parameter(&"tear_seed", seed)

# Draws the card with the shader while it tilts, is off the table, flies or
# is torn, and without it otherwise.
func _update_shader() -> void:
	var active := _torn or _tilting or _lift != 0.0 or _flight < 1.0
	if active and _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"card_size", _card.size)
	_card.material = _material if active else null
	# Before the first frame drawn with the shader, and once more when it
	# stops, so the highlight lies flat again.
	_update_shader_parameters()
	set_process(active)

# How much the card shimmers for its rarity (RARITY_SHINE): nothing while it
# is face down.
func _rarity_shine() -> float:
	if not _card.revealed or _card.data == null:
		return 0.0
	return RARITY_SHINE[_card.data.rarity]

# The card may move, so its transform is passed again every frame, to the
# card's material and the items' copies of it. The highlight's shader gets the
# same tilt, lift and flight.
func _update_shader_parameters() -> void:
	var xform := _card.get_global_transform()
	var offset := _flight_offset()
	if highlight != null:
		_set_projection_parameters(highlight.material as ShaderMaterial, offset)
	for shader_material in _get_materials():
		_set_projection_parameters(shader_material, offset)
		shader_material.set_shader_parameter(&"card_origin", xform.origin)
		shader_material.set_shader_parameter(&"card_x", xform.x)
		shader_material.set_shader_parameter(&"card_y", xform.y)
		shader_material.set_shader_parameter(&"shine", _shine * _rarity_shine())

## The card's global rect where it is drawn: where it is, or on its way
## there while it flies (land_from()). Leaves out the tilt and the lift's
## growth.
func get_drawn_rect() -> Rect2:
	var rect := _card.get_global_rect()
	rect.position += _flight_offset()
	return rect

# How far from its place the card is drawn while it flies, zero once landed.
func _flight_offset() -> Vector2:
	return (_flight_from - _card.get_global_transform().origin) * (1.0 - _flight)

# The materials drawn with the shader: the card's, once made, and the items'
# copies of it.
func _get_materials() -> Array[ShaderMaterial]:
	var materials := _item_materials.duplicate()
	if _material != null:
		materials.append(_material)
	return materials

# Sets the uniforms of card_projection.gdshaderinc, which say how the card is
# turned, lifted and moved, on `shader_material`.
func _set_projection_parameters(shader_material: ShaderMaterial, offset: Vector2) -> void:
	shader_material.set_shader_parameter(&"tilt", _tilt)
	shader_material.set_shader_parameter(&"max_angle", _max_tilt)
	shader_material.set_shader_parameter(&"lift", _lift)
	shader_material.set_shader_parameter(&"offset", offset)
