## A grid of cards, each in a CardFrame, shown as large as fits in a given
## room (show_cards()), that scrolls when even the smallest scale doesn't fit
## them all (by dragging it on a touch screen), with `padding` around the
## cards inside the scrolling area. Used by CardViewer and by GameOverDialog's
## deck tab.
##
## The cards ignore the mouse, so the grid can be dragged to scroll over them.
## A click on a card is a press and release in about the same place
## (CardPress), which a drag to scroll never is: it emits card_clicked. A
## right-click or a long press on a card emits card_viewed.
class_name CardGrid extends ScrollContainer

## Emitted when the player clicks (or taps) a shown card.
signal card_clicked(card: Card)
## Emitted when the player right-clicks or long-presses a shown card, to see
## it large.
signal card_viewed(card: Card)

const CARD_SPACING := 16

## Space around the cards, inside the scrolling area, added to the room
## show_cards() is given. Set it before show_cards().
var padding := 0:
	set(value):
		padding = value
		for side : StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
			_margin.add_theme_constant_override(side, padding)

var _margin : MarginContainer
var _grid : GridContainer
# The last left press on the grid: a click, a long press or a drag.
var _press := CardPress.new(self)

# --- Lifecycle ---

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_margin = MarginContainer.new()
	_margin.name = "Margin"
	_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_margin)
	_grid = GridContainer.new()
	_grid.name = "Cards"
	# Passes clicks on to the scroll container, which scrolls by dragging.
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_theme_constant_override(&"h_separation", CARD_SPACING)
	_grid.add_theme_constant_override(&"v_separation", CARD_SPACING)
	_grid.gui_input.connect(_on_grid_input)
	_margin.add_child(_grid)

# --- Showing ---

## Replaces the shown cards with `cards` (not yet in the tree), in order,
## each scaled between `min_scale` and `max_scale` so they fill as much of
## `room` as possible, trying every column count. The grid then gets as many
## columns as fit at that scale: never more rows than the best fit, so they
## still fit, unless `min_scale` was too large and the rest scroll. The cards
## never take more height than `room`; `padding` comes on top of it.
func show_cards(cards: Array[Card], room: Vector2, min_scale: float, max_scale: float) -> void:
	for frame in _grid.get_children():
		_grid.remove_child(frame)
		frame.queue_free()
	var card_scale := _fit_grid(cards, room, min_scale, max_scale)
	for card in cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(CardFrame.create(card, card_scale))
	custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, room.y) + padding * 2

## The cards shown, in order.
func get_cards() -> Array[Card]:
	return CardFrame.get_cards(_grid)

## The scale the cards are shown at.
func get_card_scale() -> float:
	var cards := get_cards()
	return cards[0].scale.x if not cards.is_empty() else 1.0

# Sets the grid's columns and returns the scale for `cards` in `room` (see
# show_cards()).
func _fit_grid(cards: Array[Card], room: Vector2, min_scale: float, max_scale: float) -> float:
	if cards.is_empty():
		return 1.0
	var card_size := cards[0].size
	var best := 0.0
	for columns in range(1, cards.size() + 1):
		var rows := ceili(cards.size() / float(columns))
		best = maxf(best, minf(_fit_scale(columns, card_size.x, room.x),
				_fit_scale(rows, card_size.y, room.y)))
	var card_scale := clampf(best, min_scale, max_scale)
	_grid.columns = clampi(floori((room.x + CARD_SPACING) / (card_size.x * card_scale + CARD_SPACING)),
			1, cards.size())
	return card_scale

# The scale at which `count` cards of `length` (and CARD_SPACING between them)
# fill `room`.
static func _fit_scale(count: int, length: float, room: float) -> float:
	return (room - CARD_SPACING * (count - 1)) / (length * count)

# --- Input ---

func _on_grid_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null:
		return
	var card := _card_at(button.position)
	if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		if card != null:
			card_viewed.emit(card)
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		if card != null:
			_press.start(button.global_position, card_viewed.emit.bind(card))
	elif _press.end(button.global_position) and card != null:
		card_clicked.emit(card)

# The shown card at `point`, in the grid's own coordinates, or null if none.
func _card_at(point: Vector2) -> Card:
	for child in _grid.get_children():
		var frame := child as Control
		if frame.get_rect().has_point(point):
			return Card.get_child_cards(frame)[0]
	return null
