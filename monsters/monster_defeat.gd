## How the monster's defeat looks. When the monster's starting card is lost
## (Card.discard(): the monster has no discard pile, so the card is only
## freed), this tears it up on screen: copies of it take its place, each
## drawing one of its quarters (GRID, Card.tear()), and fly apart to the rip
## sound, while the rest of its row (its revealed cards) fades out.
##
## The boss's card (RunManager.is_boss_fight()) first glides to the centre of
## the screen, growing (CENTRE_*), there swells and shakes (FLARE_*) and holds
## still a moment (HOLD_DURATION); then its quarters fly
## further (BOSS_STRENGTH), with a gold flash over the whole screen
## (UiTheme.GOLD), the screen shaking and a burst of paper scraps.
##
## Purely visual: the real card is freed and the game ends as before, and
## the cards left in the row are only made transparent. With animations off
## (Animations) nothing plays. The win dialog waits for `finished`
## (GameOverDialog, get_playing()), then it frees itself; the boss's credits
## roll on their own delay, which outlasts it. It draws
## on the board, above its cards (Card.MOVING_Z_INDEX), and its flash on its
## own canvas layer, FLASH_LAYER.
class_name MonsterDefeat extends Node2D

## Emitted once the pieces have flown off and faded.
signal finished

## The group it is in while it plays (get_playing()).
const GROUP := &"monster_defeat"
## The columns and rows of pieces the card rips into: quarters.
const GRID := Vector2i(2, 2)
## How a piece flies (_fling()), by its centre's offset from the card's
## (-0.5 to 0.5 on each axis): sideways by the offset times FLING_SPREAD
## pixels, turning by it times FLING_SPIN radians, up by FLING_RISE (and the
## top pieces by half the spread more) then down by FLING_FALL, fading out over
## the second half of FLING_DURATION seconds. The boss's card's pieces fly
## BOSS_STRENGTH times as far up, aside and turned.
const FLING_SPREAD := 600.0
const FLING_SPIN := 1.4
const FLING_RISE := 50.0
const FLING_FALL := 450.0
const FLING_DURATION := 0.9
const BOSS_STRENGTH := 2.2
## Seconds the rest of the monster's row takes to fade out.
const FADE_DURATION := 0.6
## The boss's card glides to the centre of the screen over CENTRE_DURATION,
## growing to CENTRE_GROWTH times its size on the board.
const CENTRE_DURATION := 0.45
const CENTRE_GROWTH := 1.6
## There it swells to FLARE_GROWTH times that size over
## FLARE_DURATION, shaking up to FLARE_SHAKE pixels, then holds still for
## HOLD_DURATION before it rips.
const FLARE_GROWTH := 1.15
const FLARE_DURATION := 0.5
const FLARE_SHAKE := 8.0
const HOLD_DURATION := 0.15
## The flash: its canvas layer (above the hand and the HUD, with the reveal
## display, which is empty once the game is over), how opaque it starts and
## how long it takes to fade.
const FLASH_LAYER := 4
const FLASH_ALPHA := 0.85
const FLASH_DURATION := 0.7
## The screen shakes by up to SHAKE_DISTANCE pixels, easing to rest over
## SHAKE_DURATION seconds.
const SHAKE_DISTANCE := 18.0
const SHAKE_DURATION := 0.6
## The paper scraps: how many, how long each lives, and their color, the same
## as the torn edges' (card_tear.gdshaderinc's TEAR_PAPER).
const SCRAP_COUNT := 70
const SCRAP_LIFETIME := 1.2
const PAPER_COLOR := Color(0.94, 0.9, 0.8)

# The viewport's canvas transform before the shake (_shake()), put back when
# it ends or this leaves the tree; _shaking is true until then.
var _rest_canvas := Transform2D.IDENTITY
var _shaking := false

# --- Lifecycle ---

func _exit_tree() -> void:
	if _shaking:
		get_viewport().global_canvas_transform = _rest_canvas

# --- Lookup ---

## The defeat playing under `scene` (the game scene), or null. Only under
## it: a defeat outside a game scene (a test's play area) is no game's.
static func get_playing(scene: Node) -> MonsterDefeat:
	for node in scene.get_tree().get_nodes_in_group(GROUP):
		if scene.is_ancestor_of(node):
			return node as MonsterDefeat
	return null

# --- Defeats ---

## Tears up `card`, the monster's starting card being lost from `row`, and
## fades out the rest of `row` (see the class comment). Call it while `card` is
## still in `row`. Does nothing with animations off or for a card of the
## player's side.
static func play(card: Card, row: SideNode) -> void:
	if not Animations.enabled or row.side != Side.Type.MONSTER:
		return
	var defeat := MonsterDefeat.new()
	defeat.top_level = true
	defeat.z_index = Card.MOVING_Z_INDEX
	row.get_parent().add_child(defeat)
	defeat.add_to_group(GROUP)
	for other in Card.get_child_cards(row):
		if other != card:
			defeat.create_tween().tween_property(other, ^"modulate:a", 0.0, FADE_DURATION)
	if RunManager.is_boss_fight():
		defeat._play_boss(card)
	else:
		defeat._play_monster(card)

func _play_monster(card: Card) -> void:
	Audio.play_sfx(Audio.Sfx.CARD_RIP)
	_rip(card, card.get_global_transform(), 1.0)
	await Animations.wait(self, FLING_DURATION)
	_finish()

func _play_boss(card: Card) -> void:
	var whole := _add_copy(card)
	whole.glow_color = card.glow_color
	_place(whole, card.get_global_transform(), whole.size * 0.5)
	var centre := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_IN_OUT)
	centre.tween_property(whole, ^"position", get_viewport_rect().size * 0.5 - whole.pivot_offset,
			CENTRE_DURATION)
	centre.tween_property(whole, ^"scale", whole.scale * CENTRE_GROWTH, CENTRE_DURATION)
	await centre.finished
	var flare := create_tween().set_parallel()
	flare.tween_property(whole, ^"scale", whole.scale * FLARE_GROWTH, FLARE_DURATION) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	flare.tween_method(_jitter.bind(whole, whole.position), 0.0, 1.0, FLARE_DURATION)
	await flare.finished
	await Animations.wait(self, HOLD_DURATION)
	var xform := whole.get_global_transform()
	whole.queue_free()
	Audio.play_sfx(Audio.Sfx.CARD_RIP)
	_flash()
	_shake()
	_burst(xform * (whole.size * 0.5))
	_rip(whole, xform, BOSS_STRENGTH)
	await Animations.wait(self, FLING_DURATION)
	_finish()

func _finish() -> void:
	finished.emit()
	queue_free()

# --- Pieces ---

# Shows the GRID of torn copies of `card` where `xform` (global) puts it,
# each flung apart by `strength` (_fling()). Doesn't wait for them.
func _rip(card: Card, xform: Transform2D, strength: float) -> void:
	var seed := randf() * 100.0
	for i in GRID.x * GRID.y:
		var piece := _add_copy(card)
		var cell := Vector2(i % GRID.x, floorf(float(i) / GRID.x))
		var centre := (cell + Vector2(0.5, 0.5)) / Vector2(GRID)
		_place(piece, xform, centre * card.size)
		piece.tear(i, GRID, seed)
		_fling(piece, centre - Vector2(0.5, 0.5), strength)

# A copy of `card` (Card.create_copy()) under this node, without its glow
# and ignoring the mouse, so it neither tilts nor takes clicks.
func _add_copy(card: Card) -> Card:
	var copy := card.create_copy()
	copy.glow_color = Color.TRANSPARENT
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(copy)
	copy.size = card.size
	return copy

# Puts `copy` where the global transform `xform` draws a card, turning and
# scaling around `pivot` (in the card's pixels) from now on. A Control is
# drawn at position + pivot + RS * (p - pivot), RS its rotation and scale.
static func _place(copy: Card, xform: Transform2D, pivot: Vector2) -> void:
	copy.pivot_offset = pivot
	copy.rotation = xform.get_rotation()
	copy.scale = xform.get_scale()
	copy.position = xform.origin - pivot + xform.basis_xform(pivot)

# Flies `piece` away: `offset` is its centre's offset from the card's, -0.5
# (left or top edge) to 0.5 on each axis, and `strength` scales how far (see
# FLING_*).
func _fling(piece: Card, offset: Vector2, strength: float) -> void:
	var side := offset + Vector2(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
	var start := piece.position
	var tween := create_tween().set_parallel()
	tween.tween_property(piece, ^"position:x", start.x + side.x * FLING_SPREAD * strength,
			FLING_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# The lower pieces turn the other way to the upper ones beside them.
	var turn := (side.x - side.y * 0.5) * FLING_SPIN * strength
	tween.tween_property(piece, ^"rotation", piece.rotation + turn,
			FLING_DURATION).set_ease(Tween.EASE_OUT)
	tween.tween_property(piece, ^"modulate:a", 0.0, FLING_DURATION * 0.5) \
			.set_delay(FLING_DURATION * 0.5)
	var arc := create_tween().set_trans(Tween.TRANS_QUAD)
	var rise := (FLING_RISE - side.y * FLING_SPREAD * 0.5) * strength
	arc.tween_property(piece, ^"position:y", start.y - rise,
			FLING_DURATION * 0.25).set_ease(Tween.EASE_OUT)
	arc.tween_property(piece, ^"position:y", start.y + FLING_FALL, FLING_DURATION * 0.75) \
			.set_ease(Tween.EASE_IN)

# Shakes `card` around `rest`, more as `progress` goes from 0 to 1.
static func _jitter(progress: float, card: Card, rest: Vector2) -> void:
	card.position = rest + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) \
			* FLARE_SHAKE * progress

# --- Boss effects ---

# Fills the screen with gold, fading out over FLASH_DURATION.
func _flash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = FLASH_LAYER
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = UiTheme.GOLD
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.modulate.a = FLASH_ALPHA
	create_tween().tween_property(rect, ^"modulate:a", 0.0, FLASH_DURATION) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

# Shakes the whole screen, every canvas layer with it (the viewport's global
# canvas transform), easing back to rest over SHAKE_DURATION.
func _shake() -> void:
	_rest_canvas = get_viewport().global_canvas_transform
	_shaking = true
	var tween := create_tween()
	tween.tween_method(_shake_step, 1.0, 0.0, SHAKE_DURATION)
	tween.tween_callback(_end_shake)

func _shake_step(strength: float) -> void:
	var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * SHAKE_DISTANCE * strength
	get_viewport().global_canvas_transform = _rest_canvas.translated(offset)

func _end_shake() -> void:
	get_viewport().global_canvas_transform = _rest_canvas
	_shaking = false

# Bursts paper scraps out from `at` (global), falling and fading.
func _burst(at: Vector2) -> void:
	var scraps := CPUParticles2D.new()
	scraps.position = at
	scraps.one_shot = true
	scraps.explosiveness = 1.0
	scraps.amount = SCRAP_COUNT
	scraps.lifetime = SCRAP_LIFETIME
	scraps.direction = Vector2.UP
	scraps.spread = 180.0
	scraps.initial_velocity_min = 250.0
	scraps.initial_velocity_max = 800.0
	scraps.gravity = Vector2(0.0, 1100.0)
	scraps.angle_min = 0.0
	scraps.angle_max = 360.0
	scraps.angular_velocity_min = -720.0
	scraps.angular_velocity_max = 720.0
	scraps.scale_amount_min = 5.0
	scraps.scale_amount_max = 12.0
	scraps.color = PAPER_COLOR
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	scraps.color_ramp = fade
	add_child(scraps)
	scraps.emitting = true
