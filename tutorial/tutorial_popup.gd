## The tutorial's window (Tutorial): a title, a text and its buttons, over a
## backdrop that dims the board and takes every click and tap, so nothing
## but the window's buttons can be pressed while it shows. A ring pulses
## around what the step points at, which the backdrop leaves undimmed.
## Pressing a button hides the window and emits `closed`. The buttons sit
## on the title's line, so the window takes as little height as it can.
##
## A window with no buttons waits for the player to do what it says
## (TutorialStep.until()): nothing of it takes a click, so the board can be
## played around it, and it doesn't dim the board, only rings its target.
## Tutorial closes it (close()) once the player has done it, and hides it
## while the card viewer covers the board (set_covered()). The ring hides
## while the player holds a card (set_ring_hidden()), so it doesn't get in
## the way of where the card goes.
##
## The window is centred over the rows (BOARD_CENTER_X), not the screen, so
## the column right of them (the shift token, End Turn and the piles) always
## shows, ring and all.
##
## Its own canvas layer (LAYER), above every layer of the game, the card
## viewer's included. It runs while the tree is paused, as Tutorial pauses
## it while a window shows. On a phone (MobileUi) the window, its text and
## its buttons are larger.
class_name TutorialPopup extends CanvasLayer

## Emitted when the window closes: `button` is the index in show_window()'s
## `buttons` of the one pressed, or -1 if it was closed with close().
signal closed(button: int)

## Above the card viewer's overlay (CardViewer, 5).
const LAYER := 6
## The middle of the rows, which run from x 160 to 1460 (game.tscn).
const BOARD_CENTER_X := 810.0
## The width of the window's text, its text sizes and its buttons' size, on
## desktop and on a phone (MobileUi). On a phone the window is as wide as
## the rows.
const WIDTH := 900.0
const MOBILE_WIDTH := 1240.0
const TITLE_FONT_SIZE := 36
const MOBILE_TITLE_FONT_SIZE := 52
const TEXT_FONT_SIZE := 28
const MOBILE_TEXT_FONT_SIZE := 40
const BUTTON_SIZE := Vector2(240.0, 64.0)
const MOBILE_BUTTON_SIZE := Vector2(360.0, 100.0)
## The gap between the window and the screen's edge, and inside the window.
const MARGIN := 32
const PADDING := 28
const SPACING := 20
## The main menu's colors: a dark night blue, and gold for the border, the
## title and the ring.
const BACKGROUND_COLOR := Color(0.05, 0.06, 0.1, 0.96)
const GOLD := Color(0.95, 0.8, 0.5)
const BORDER_WIDTH := 3
const CORNER_RADIUS := 12
## How dark the backdrop dims the board.
const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.45)
## The ring: its gap around the target, its width, how much wider it gets at
## the top of a pulse, and how many seconds a pulse takes. The pulse is a
## purely visual effect: it doesn't pulse while animations are off.
const RING_GAP := 10.0
const RING_WIDTH := 6.0
const RING_PULSE := 6.0
const PULSE_PERIOD := 1.2

var _backdrop : Control
var _panel : PanelContainer
var _title : Label
var _text : Label
var _buttons : HBoxContainer
# The window's place on the screen (TutorialStep.Place).
var _place := TutorialStep.Place.MIDDLE
# What the ring goes around, in the board's coordinates; no size for none.
var _target := Rect2()
# Seconds into the ring's current pulse.
var _pulse_time := 0.0
# True while the window is open, even while covered (set_covered()).
var _open := false
var _covered := false
var _ring_hidden := false

# --- Lifecycle ---

func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_hide_window()

func _build() -> void:
	_backdrop = Control.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.draw.connect(_draw_backdrop)
	add_child(_backdrop)
	_panel = PanelContainer.new()
	_panel.name = "Window"
	_panel.add_theme_stylebox_override(&"panel", _panel_style())
	_panel.minimum_size_changed.connect(_place_window)
	# Only its buttons take clicks, so a window with none lets every one through.
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"separation", SPACING)
	_panel.add_child(content)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override(&"separation", SPACING)
	content.add_child(header)
	_title = _add_label(header, "Title", MOBILE_TITLE_FONT_SIZE if MobileUi.enabled else TITLE_FONT_SIZE)
	_title.add_theme_color_override(&"font_color", GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_theme_constant_override(&"separation", SPACING)
	header.add_child(_buttons)
	_text = _add_label(content, "Text", MOBILE_TEXT_FONT_SIZE if MobileUi.enabled else TEXT_FONT_SIZE)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = MOBILE_WIDTH if MobileUi.enabled else WIDTH

func _add_label(parent: Node, label_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND_COLOR
	style.border_color = GOLD
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(PADDING)
	return style

# --- Window ---

## Shows the window with `title_text`, `body` and a button for each of
## `buttons`, at `place`, with the ring around `target` (in the board's
## coordinates; a rect with no size for none). The first button takes the
## focus, so Enter presses it. With no `buttons`, the window waits for the
## player (see the class comment) until close().
func show_window(title_text: String, body: String, buttons: Array[String],
		target: Rect2 = Rect2(), place: TutorialStep.Place = TutorialStep.Place.MIDDLE) -> void:
	_title.text = title_text
	_text.text = body
	_target = target
	_place = place
	# Queued, not freed: the window may show again while the button that
	# closed it is still emitting.
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	for i in buttons.size():
		_buttons.add_child(_new_button(buttons[i], i))
	_buttons.visible = not buttons.is_empty()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE if buttons.is_empty() else Control.MOUSE_FILTER_STOP
	_open = true
	_update_visible()
	_pulse_time = 0.0
	set_process(Animations.enabled)
	_place_window()
	_backdrop.queue_redraw()
	if not buttons.is_empty():
		(_buttons.get_child(0) as Button).grab_focus()

## Closes the window without a button pressed, emitting `closed` with -1.
func close() -> void:
	_hide_window()
	closed.emit(-1)

## Hides the window while `covered`, and shows it again after, if still open.
func set_covered(covered: bool) -> void:
	_covered = covered
	_update_visible()

## Hides the ring while `hidden`, and shows it again after.
func set_ring_hidden(hidden: bool) -> void:
	_ring_hidden = hidden
	_backdrop.queue_redraw()

## True while the ring shows: the window is open with a target, and the
## ring isn't hidden (set_ring_hidden()).
func shows_ring() -> bool:
	return _open and _target.has_area() and not _ring_hidden

## True while the window is open, even while covered (set_covered()).
func is_showing() -> bool:
	return _open

## True while the window is open with no buttons, waiting for the player.
func waits_for_player() -> bool:
	return _open and not _buttons.visible

## The window's title and text, and its buttons. For tests and the game
## driver.
func get_title() -> String:
	return _title.text

func get_text() -> String:
	return _text.text

func get_buttons() -> Array[Button]:
	var buttons : Array[Button] = []
	buttons.assign(_buttons.get_children())
	return buttons

## Where the ring goes, in the board's coordinates (no size for none).
func get_target() -> Rect2:
	return _target

## The window's rect on the screen.
func get_window_rect() -> Rect2:
	return _panel.get_global_rect()

func _new_button(button_text: String, index: int) -> Button:
	var button := Button.new()
	button.name = "Button%d" % index
	button.text = button_text
	button.custom_minimum_size = MOBILE_BUTTON_SIZE if MobileUi.enabled else BUTTON_SIZE
	button.add_theme_font_size_override(&"font_size",
			MOBILE_TEXT_FONT_SIZE if MobileUi.enabled else TEXT_FONT_SIZE)
	Audio.bind_button(button)
	button.pressed.connect(_on_button_pressed.bind(index))
	return button

func _on_button_pressed(index: int) -> void:
	_hide_window()
	closed.emit(index)

func _hide_window() -> void:
	_open = false
	_update_visible()
	set_process(false)

func _update_visible() -> void:
	visible = _open and not _covered

# At its smallest size for its text, centred over the rows, at the top or
# bottom edge of the screen or in the middle for `_place`.
func _place_window() -> void:
	_panel.reset_size()
	var window := _panel.size
	var screen := _backdrop.size
	var y := (screen.y - window.y) / 2.0
	match _place:
		TutorialStep.Place.TOP:
			y = MARGIN
		TutorialStep.Place.BOTTOM:
			y = screen.y - window.y - MARGIN
	_panel.position = Vector2(BOARD_CENTER_X - window.x / 2.0, y)

# --- Ring ---

func _process(delta: float) -> void:
	_pulse_time = fmod(_pulse_time + delta, PULSE_PERIOD)
	_backdrop.queue_redraw()

# Dims the screen around the target, leaving it lit, with the ring around
# it; dims all of it if there is no target. A window waiting for the player
# dims nothing: they play on the board around it.
func _draw_backdrop() -> void:
	var screen := Rect2(Vector2.ZERO, _backdrop.size)
	var dims := not waits_for_player()
	if not _target.has_area():
		if dims:
			_backdrop.draw_rect(screen, DIM_COLOR)
		return
	var hole := _target.grow(RING_GAP).intersection(screen)
	# Above, below, left and right of the hole.
	var dimmed : Array[Rect2] = [
		Rect2(screen.position, Vector2(screen.size.x, hole.position.y - screen.position.y)),
		Rect2(Vector2(screen.position.x, hole.end.y), Vector2(screen.size.x, screen.end.y - hole.end.y)),
		Rect2(Vector2(screen.position.x, hole.position.y), Vector2(hole.position.x - screen.position.x, hole.size.y)),
		Rect2(Vector2(hole.end.x, hole.position.y), Vector2(screen.end.x - hole.end.x, hole.size.y)),
	]
	if dims:
		for rect in dimmed:
			_backdrop.draw_rect(rect, DIM_COLOR)
	if _ring_hidden:
		return
	var swell := 0.5 - 0.5 * cos(TAU * _pulse_time / PULSE_PERIOD)
	_backdrop.draw_rect(hole, GOLD, false, RING_WIDTH + RING_PULSE * swell)
