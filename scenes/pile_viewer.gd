## Shows every card in a pile (CardPile) when the player clicks it: a dialog
## with the pile's title and card count, a note on how the cards are ordered
## and a grid of the cards, in the order and with the note the pile gives
## (CardPile.get_view_cards(), get_view_note()); the draw pile hides its real
## order. It shows the pile as it was when opened. The grid scrolls once it
## has more than MAX_VISIBLE_ROWS rows.
##
## Not exclusive, so it never blocks the game over dialog (only one exclusive
## dialog can be open at a time). It closes when the game ends, and as a popup
## window (popup_window) when the player clicks outside it. Its Close button
## and Escape close it too; it has no close button in its title bar. Its
## content is built in code, like GameOverDialog's.
class_name PileViewer extends AcceptDialog

const COLUMNS := 6
const MAX_VISIBLE_ROWS := 3
const CARD_SPACING := 16
const EMPTY_TEXT := "No cards."
const TITLE_FORMAT := "%s (%d)"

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
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", CARD_SPACING)
	_grid.add_theme_constant_override(&"v_separation", CARD_SPACING)
	_scroll.add_child(_grid)

# --- Showing ---

## Opens the dialog showing `pile`'s cards.
func show_pile(pile: CardPile) -> void:
	title = TITLE_FORMAT % [pile.view_title, pile.cards.size()]
	for card in get_shown_cards():
		_grid.remove_child(card)
		card.queue_free()
	var shown := pile.get_view_cards()
	for data in shown:
		var card := Card.create(data)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# A container sizes its children to their minimum size.
		card.custom_minimum_size = card.size
		_grid.add_child(card)
	_note.text = pile.get_view_note() if not shown.is_empty() else EMPTY_TEXT
	_scroll.custom_minimum_size.y = _rows_height()
	# Shrinks to the new content: a popup only grows to fit on its own.
	reset_size()
	popup_centered()

## The cards shown, in order.
func get_shown_cards() -> Array[Card]:
	return Card.get_child_cards(_grid)

# The height of up to MAX_VISIBLE_ROWS rows of the shown cards; more rows
# scroll.
func _rows_height() -> float:
	var cards := get_shown_cards()
	if cards.is_empty():
		return 0.0
	var rows := mini(ceili(cards.size() / float(COLUMNS)), MAX_VISIBLE_ROWS)
	return rows * cards[0].size.y + (rows - 1) * CARD_SPACING
