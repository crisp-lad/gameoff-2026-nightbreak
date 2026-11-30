## Pushes the grass background's blades aside (the push_* uniforms of
## grass.gdshaderinc): every card on screen leans the blades around it outward
## a little (RESTING_STRENGTH), a moving card pushes them right over
## (MOVING_STRENGTH), and so does the cursor while the left mouse button is
## held (on a phone, while a finger is down: touch arrives as the mouse).
## Whatever moves leaves a trail, a copy of its rect every half of its smaller
## side, whose push fades over TRAIL_FADE seconds, so the grass springs back
## once it has passed. A card that stops, or the released cursor, eases back
## over the same time.
##
## A child of ShiftBackground (shift_token.tscn), whose material it sets.
## Cards are found through CardMotion.GROUP and push from where they are drawn
## (CardMotion.get_drawn_rect()), so a card flying into play pushes along its
## flight. Cards in windows (the card viewer, dialogs), hidden or off screen
## don't push. The shader takes MAX_PUSHERS, and each pixel's blades react to
## the first few near it, so pushers are listed by importance: the cursor,
## moving cards, the trail (newest first), then resting cards, and past
## MAX_PUSHERS the last are left out. Purely visual: with animations off
## nothing is pushed, and it doesn't run where ShiftToken turns it off
## (`grass_motion`, and on a phone, where the background has no grass).
class_name GrassPush extends Node

## Most pushers the shader takes (the size of its push_* arrays).
const MAX_PUSHERS := 32
## How hard a resting card pushes, and a moving card or the held cursor, 0 to 1.
const RESTING_STRENGTH := 0.35
const MOVING_STRENGTH := 1.0
## How fast, per second, a pusher's push rises when it starts moving.
const PUSH_IN_SPEED := 8.0
## Seconds a trail takes to fade, and a stopped pusher to ease back.
const TRAIL_FADE := 0.8
## Pixels of radius the held cursor pushes.
const CURSOR_RADIUS := 32.0
## Pixels a card's centre must move in a frame for it to count as moving.
const MOVE_THRESHOLD := 0.5
## Pixels past the screen's edges within which a card still pushes.
const SCREEN_MARGIN := 64.0

## Something pushing the grass: a rect in the background's pixels and how
## hard it pushes, 0 to 1.
class Pusher:
	var rect : Rect2
	var strength : float
	# The centre where it last left a trail (_leave_trail()).
	var trail_from : Vector2

# The cards pushing, by their CardMotion, found again every frame.
var _cards : Dictionary[CardMotion, Pusher] = {}
var _cursor := Pusher.new()
# Oldest first.
var _trail : Array[Pusher] = []
# The pushers the shader was last given, in its order.
var _sent : Array[Pusher] = []

@onready var _background := get_parent() as ShiftBackground

# --- Lifecycle ---

func _process(delta: float) -> void:
	update(delta, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
			_background.get_local_mouse_position())

# The material is shared, so a background drawn later starts unpushed.
func _exit_tree() -> void:
	_clear()

# --- Pushing ---

## Moves the pushers on by `delta` seconds and gives them to the shader. The
## cursor pushes at `cursor_position` (in the background's pixels) while
## `cursor_held`. Called every frame; tests call it directly.
func update(delta: float, cursor_held: bool, cursor_position: Vector2) -> void:
	if not Animations.enabled:
		_clear()
		return
	_update_cursor(delta, cursor_held, cursor_position)
	var moving : Array[Pusher] = []
	var resting : Array[Pusher] = []
	_update_cards(delta, moving, resting)
	_fade_trail(delta)
	var trail : Array[Pusher] = _trail.duplicate()
	trail.reverse()
	var pushers : Array[Pusher] = [_cursor]
	for group : Array[Pusher] in [moving, trail, resting]:
		pushers.append_array(group)
	_send(pushers)

## The pushers the shader was last given, in its order.
func get_pushers() -> Array[Pusher]:
	var pushers : Array[Pusher] = _sent.duplicate()
	return pushers

# The cursor appears where it is pressed, rather than sweeping a trail over
# from where it was last released.
func _update_cursor(delta: float, held: bool, at: Vector2) -> void:
	if held:
		if _cursor.strength <= 0.0:
			_cursor.trail_from = at
		_cursor.rect = Rect2(at - Vector2.ONE * CURSOR_RADIUS, Vector2.ONE * CURSOR_RADIUS * 2.0)
	_ease(_cursor, MOVING_STRENGTH if held else 0.0, delta)
	if held:
		_leave_trail(_cursor)

# Finds the cards pushing now, sorted into `moving` and `resting`.
func _update_cards(delta: float, moving: Array[Pusher], resting: Array[Pusher]) -> void:
	var screen := Rect2(Vector2.ZERO, _background.size).grow(SCREEN_MARGIN)
	var cards : Dictionary[CardMotion, Pusher] = {}
	for node in get_tree().get_nodes_in_group(CardMotion.GROUP):
		var motion := node as CardMotion
		var card := motion.get_parent() as CanvasItem
		if motion.get_viewport() != get_viewport() or not card.is_visible_in_tree():
			continue
		var rect := motion.get_drawn_rect()
		rect.position -= _background.global_position
		if not rect.intersects(screen):
			continue
		var pusher : Pusher
		var moved := false
		if _cards.has(motion):
			pusher = _cards[motion]
			moved = rect.get_center().distance_to(pusher.rect.get_center()) > MOVE_THRESHOLD
		else:
			pusher = Pusher.new()
			pusher.strength = RESTING_STRENGTH
			pusher.trail_from = rect.get_center()
		pusher.rect = rect
		_ease(pusher, MOVING_STRENGTH if moved else RESTING_STRENGTH, delta)
		if moved:
			_leave_trail(pusher)
		(moving if pusher.strength > RESTING_STRENGTH else resting).append(pusher)
		cards[motion] = pusher
	_cards = cards

# Moves `pusher`'s strength towards `target`: quickly up (PUSH_IN_SPEED),
# slowly back down (TRAIL_FADE).
func _ease(pusher: Pusher, target: float, delta: float) -> void:
	var speed := PUSH_IN_SPEED if target > pusher.strength else 1.0 / TRAIL_FADE
	pusher.strength = move_toward(pusher.strength, target, delta * speed)

# --- Trail ---

# Leaves a copy of `pusher` behind once it has moved half its smaller side
# since the last.
func _leave_trail(pusher: Pusher) -> void:
	var centre := pusher.rect.get_center()
	var spacing := minf(pusher.rect.size.x, pusher.rect.size.y) / 2.0
	if centre.distance_to(pusher.trail_from) < spacing:
		return
	pusher.trail_from = centre
	var point := Pusher.new()
	point.rect = pusher.rect
	point.strength = pusher.strength
	_trail.append(point)
	if _trail.size() > MAX_PUSHERS:
		_trail.pop_front()

func _fade_trail(delta: float) -> void:
	for point in _trail:
		point.strength -= delta / TRAIL_FADE
	_trail = _trail.filter(func(point: Pusher) -> bool: return point.strength > 0.0)

# --- Shader ---

# Gives the shader the first MAX_PUSHERS of `pushers` that push at all.
func _send(pushers: Array[Pusher]) -> void:
	var sent : Array[Pusher] = []
	var rects := PackedVector4Array()
	var strengths := PackedFloat32Array()
	rects.resize(MAX_PUSHERS)
	strengths.resize(MAX_PUSHERS)
	for pusher in pushers:
		if sent.size() == MAX_PUSHERS:
			break
		if pusher.strength <= 0.0:
			continue
		var centre := pusher.rect.get_center()
		var half := pusher.rect.size / 2.0
		rects[sent.size()] = Vector4(centre.x, centre.y, half.x, half.y)
		strengths[sent.size()] = pusher.strength
		sent.append(pusher)
	# Nothing to tell a shader that already pushes nothing.
	if sent.is_empty() and _sent.is_empty():
		return
	_sent = sent
	_background.set_shader_parameter(&"push_rects", rects)
	_background.set_shader_parameter(&"push_strengths", strengths)
	_background.set_shader_parameter(&"push_count", sent.size())

func _clear() -> void:
	_cards.clear()
	_trail.clear()
	_cursor.strength = 0.0
	_send([])
