## Shows a monster card that is being revealed (Combat) large in the middle of
## the screen for a few seconds, so the player can read it, then flies it to
## its place in the play area. It shows a copy made from the card's data: the
## real card can't leave its play area, since leaving play would clear it, so
## it is hidden until the copy lands. Its own canvas layer, above every other,
## so nothing covers the card; the backdrop dims the rest of the screen and,
## while the card is in the middle, takes mouse clicks: a click skips the
## rest of the hold and sends the card to its place right away. No
## camera, so the board's global positions line up with this layer's.
class_name RevealDisplay extends CanvasLayer

const CARD_SCENE : PackedScene = preload("res://scenes/card.tscn")
## How much the backdrop darkens the screen while a card is shown.
const BACKDROP_COLOR := Color(0.0, 0.0, 0.0, 0.5)

## How large the card is shown, relative to its size in play.
@export var card_scale : float = 2.0
## Seconds the card takes to move from the play area to the middle.
@export var appear_duration : float = 0.3
## Seconds the card stays in the middle.
@export var hold_duration : float = 2.5
## Seconds the card takes to fly from the middle to its place.
@export var fly_duration : float = 0.5

var _backdrop : ColorRect
# The card moving to the middle and holding there, while it runs. A click
# finishes it early (_on_backdrop_input()).
var _intro : Tween

# --- Lifecycle ---

func _ready() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(BACKDROP_COLOR, 0.0)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)
	# Its parent is a CanvasLayer, so the anchors are relative to the viewport.
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# --- Display ---

## Seconds show_card() takes with animations on.
func get_duration() -> float:
	return appear_duration + hold_duration + fly_duration

## A coroutine: shows `card` (a card in play, already where it goes once
## revealed, PlayArea.place_next_reveal()) face up in the middle of the
## screen, then flies it to its place. Returns once it has landed. Does nothing
## while animations are off (Animations).
func show_card(card: Card) -> void:
	if not Animations.enabled:
		return
	var shown := CARD_SCENE.instantiate() as Card
	shown.data = card.data
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shown)
	var place := card.global_position
	var place_scale := card.get_global_transform().get_scale()
	shown.global_position = place
	shown.scale = place_scale
	card.visible = false

	var middle := _backdrop.size / 2.0 - shown.size * card_scale / 2.0
	_intro = shown.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.tween_property(shown, "position", middle, appear_duration)
	_intro.tween_property(shown, "scale", Vector2.ONE * card_scale, appear_duration)
	_intro.tween_property(_backdrop, "color", BACKDROP_COLOR, appear_duration)
	_intro.chain().tween_interval(hold_duration)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	await _intro.finished
	_intro = null
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fly := shown.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(shown, "position", place, fly_duration)
	fly.tween_property(shown, "scale", place_scale, fly_duration)
	fly.tween_property(_backdrop, "color", Color(BACKDROP_COLOR, 0.0), fly_duration)
	await fly.finished
	shown.queue_free()
	if is_instance_valid(card):
		card.visible = true

# A left click while the card is moving to the middle or holding there
# finishes that part at once, so the card flies to its place.
func _on_backdrop_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _intro != null and _intro.is_running():
		_backdrop.accept_event()
		_intro.custom_step(appear_duration + hold_duration)
