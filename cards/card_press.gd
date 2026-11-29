## Tells a click on a card from a long press and from a drag, for the
## nodes that show cards (CardZone, CardGrid, GameOverDialog's rewards). A
## press (start()) that the mouse stays within CLICK_DISTANCE of for
## `duration` seconds is a long press: it calls the given callable then, and
## its release is no click. A release (end()) before that, still within
## CLICK_DISTANCE, is a click. Moving further is a drag: neither.
## The long press is timed in real seconds, whatever the player's animation
## speed (Settings, which scales Engine.time_scale).
## On a phone (MobileUi.enabled), touch arrives as emulated mouse clicks, so
## a tap is a click and holding a finger still is a long press. Desktops have
## no long press: a left press released near where it started is a click
## however long it lasts, and the right button is their way to the
## long-press action (Card.secondary_pressed).
class_name CardPress extends RefCounted

## How far the mouse may move from the press for it to still count as a
## click or a long press.
const CLICK_DISTANCE := 16.0
## Seconds a press must last to be a long press, unless set otherwise.
const LONG_PRESS_DURATION := 0.5

## Seconds a press must last to be a long press.
var duration := LONG_PRESS_DURATION

# The node whose mouse position a long press reads, in the same
# coordinates as the positions given to start() and end().
var _owner : CanvasItem
# Where the press started.
var _position := Vector2.ZERO
# True from start() until the press ends or turns into a long press.
var _pressing := false
# Counts the presses, so the timer of an earlier press does nothing.
var _count := 0

func _init(owner: CanvasItem) -> void:
	_owner = owner

## Starts a press at `at` (global coordinates). Calls `on_long_press` if it
## turns into a long press, only on a phone (see the class comment). A
## coroutine, but needn't be awaited.
func start(at: Vector2, on_long_press: Callable) -> void:
	_position = at
	_pressing = true
	_count += 1
	if not MobileUi.enabled:
		return
	var press := _count
	await _owner.get_tree().create_timer(duration, true, false, true).timeout
	if press == _count and _pressing and is_instance_valid(_owner) \
			and _is_near(_owner.get_global_mouse_position()):
		_pressing = false
		on_long_press.call()

## Ends the press at `at`, and returns true if it was a click: released
## before it turned into a long press, within CLICK_DISTANCE of where it
## started.
func end(at: Vector2) -> bool:
	var click := _pressing and _is_near(at)
	_pressing = false
	return click

## Handles a mouse button `event` on `card` (null if none) for a node that
## takes the input for the cards it shows (CardGrid, CardGallery): a
## right-click, or a long press, calls `on_view` with the card; a click calls
## `on_click` with it.
func handle_button(event: InputEventMouseButton, card: Card, on_click: Callable, on_view: Callable) -> void:
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if card != null:
			on_view.call(card)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if card != null:
			start(event.global_position, on_view.bind(card))
	elif end(event.global_position) and card != null:
		on_click.call(card)

func _is_near(at: Vector2) -> bool:
	return at.distance_to(_position) <= CLICK_DISTANCE
