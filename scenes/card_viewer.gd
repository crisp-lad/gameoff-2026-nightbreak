## Shows cards enlarged in a dialog, so they can be read, on a phone too: every
## card in a pile (CardPile) when the player clicks it (show_pile()), or a
## card in the hand or in play with the cards attached to it when the player
## clicks that card (show_card(), CardZone). It shows a title, a note on how
## the cards are ordered and a grid of the cards. A pile's cards are listed in
## the order and with the note the pile gives (CardPile.get_view_cards(),
## get_view_note()); the draw pile hides its real order. It shows the cards
## as they were when opened.
##
## Each card is shown in a CardFrame, as large as fits in the grid's room, up
## to the largest scale, in as many columns as fit. When even the smallest
## scale doesn't fit them all, the grid scrolls (by dragging it on a touch
## screen). Elsewhere cards are shown at CARD_SCALE, up to 6 columns and 2
## rows; on a phone (MobileUi) they are enlarged further, a single card to
## 3x.
##
## Not exclusive, so it never blocks the game over dialog (only one exclusive
## dialog can be open at a time). It closes when the game ends, and as a popup
## window (popup_window) when the player clicks outside it. Its Close button
## and Escape close it too; it has no close button in its title bar. Its
## content is built in code, like GameOverDialog's.
class_name CardViewer extends AcceptDialog

const CARD_SPACING := 16
## Off a phone, how large every card is shown.
const CARD_SCALE := 1.5
## The most room the grid of cards takes: 6 columns and 2 rows of cards at
## CARD_SCALE.
const GRID_SIZE := Vector2(1520.0, 688.0)
## On a phone: the rest of the dialog (title bar, note, button) fits around
## it in the 1920x1080 viewport. Cards are scaled between the two scales.
const MOBILE_GRID_SIZE := Vector2(1760.0, 720.0)
const MOBILE_MAX_CARD_SCALE := 3.0
const MOBILE_MIN_CARD_SCALE := 1.25
const EMPTY_TEXT := "No cards."
const TITLE_FORMAT := "%s (%d)"
## The note under a card shown with show_card() that has cards attached.
const ATTACHED_NOTE := "With its attached cards, oldest first."

var _note : Label
var _scroll : ScrollContainer
var _grid : GridContainer

# --- Lifecycle ---

func _ready() -> void:
	exclusive = false
	popup_window = true
	# An empty close icon hides the title bar's close button, and with it the
	# spot that takes the click.
	add_theme_icon_override(&"close", ImageTexture.new())
	ok_button_text = "Close"
	EventBus.game_ended.connect(func(_result: GameResult.Type) -> void: hide())
	_build_content()

func _build_content() -> void:
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", CARD_SPACING)
	add_child(content)
	_note = Label.new()
	_note.name = "Note"
	content.add_child(_note)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.name = "Cards"
	_grid.add_theme_constant_override(&"h_separation", CARD_SPACING)
	_grid.add_theme_constant_override(&"v_separation", CARD_SPACING)
	_scroll.add_child(_grid)

# --- Showing ---

## Opens the dialog showing `pile`'s cards. The current shift dims nothing on
## them (Card.create_for_display()): they aren't about to be played.
func show_pile(pile: CardPile) -> void:
	var shown : Array[Card] = []
	for data in pile.get_view_cards():
		shown.append(Card.create_for_display(data))
	var note := pile.get_view_note() if not shown.is_empty() else EMPTY_TEXT
	_show(TITLE_FORMAT % [pile.view_title, pile.cards.size()], note, shown)

## Opens the dialog showing `card` as it is now (Card.create_copy()), followed
## by the cards attached to it, oldest first.
func show_card(card: Card) -> void:
	var shown : Array[Card] = [card.create_copy()]
	for attached in card.get_attached_cards():
		shown.append(attached.create_copy())
	_show(card.data.display_name, ATTACHED_NOTE if shown.size() > 1 else "", shown)

## The cards shown, in order.
func get_shown_cards() -> Array[Card]:
	return CardFrame.get_cards(_grid)

## The scale the cards are shown at.
func get_card_scale() -> float:
	var cards := get_shown_cards()
	return cards[0].scale.x if not cards.is_empty() else 1.0

# Replaces the shown cards with `cards` (not yet in the tree) and opens the
# dialog. The note is hidden when empty.
func _show(p_title: String, note: String, cards: Array[Card]) -> void:
	title = p_title
	_note.text = note
	_note.visible = not note.is_empty()
	for frame in _grid.get_children():
		_grid.remove_child(frame)
		frame.queue_free()
	var room := MOBILE_GRID_SIZE if MobileUi.enabled else GRID_SIZE
	var card_scale := _fit_grid(cards, room)
	for card in cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(CardFrame.create(card, card_scale))
	_scroll.custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, room.y)
	# Shrinks to the new content: a popup only grows to fit on its own.
	reset_size()
	popup_centered()

# Sets the grid's columns and returns the scale that shows `cards` as large
# as possible in `room`, trying every column count, kept between the smallest
# and largest scale (always CARD_SCALE off a phone). The grid then gets as many columns as fit
# at that scale: never more rows than the best fit, so they still fit, unless
# the smallest scale was too large and the rest scroll.
func _fit_grid(cards: Array[Card], room: Vector2) -> float:
	if cards.is_empty():
		return 1.0
	var card_size := cards[0].size
	var best := 0.0
	for columns in range(1, cards.size() + 1):
		var rows := ceili(cards.size() / float(columns))
		best = maxf(best, minf(_fit_scale(columns, card_size.x, room.x),
				_fit_scale(rows, card_size.y, room.y)))
	var card_scale := CARD_SCALE
	if MobileUi.enabled:
		card_scale = clampf(best, MOBILE_MIN_CARD_SCALE, MOBILE_MAX_CARD_SCALE)
	_grid.columns = clampi(floori((room.x + CARD_SPACING) / (card_size.x * card_scale + CARD_SPACING)),
			1, cards.size())
	return card_scale

# The scale at which `count` cards of `length` (and CARD_SPACING between them)
# fill `room`.
static func _fit_scale(count: int, length: float, room: float) -> float:
	return (room - CARD_SPACING * (count - 1)) / (length * count)
