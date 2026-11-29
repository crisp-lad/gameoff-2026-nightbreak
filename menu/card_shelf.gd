## A scrolling page of cards in headed groups, for the menu screens that show
## cards to look through or pick from (CardGallery). Its content is one
## column: headings (add_heading()), rows of cards that wrap onto more lines
## (add_cards()), and any other node (add_content()), such as a monster's
## block holding a row of its own (card_row()). The cards are drawn at
## card_scale(): larger on a phone (MobileUi).
##
## The cards ignore the mouse, so the page scrolls by dragging on a touch
## screen. A click or tap on a card emits card_clicked; a right-click, or a
## long press on a phone, emits card_viewed. Only a press that doesn't move
## counts (CardPress), never the end of a drag.
##
## Unlike CardGrid, which scales a few cards to fill a given room, it shows
## any number of cards at one scale and scrolls.
class_name CardShelf extends ScrollContainer

## Emitted when the player clicks (or taps) a shown card.
signal card_clicked(card: Card)
## Emitted when the player right-clicks or long-presses a shown card, to see
## it large.
signal card_viewed(card: Card)

## How large the cards are drawn.
const CARD_SCALE := 1.0
const MOBILE_CARD_SCALE := 1.25
## Space between cards, and between the rows of the column.
const CARD_SPACING := 16
## Space around the column, inside the scrolling area, besides the room the
## cards' stat badges reach past them (StatBadge.get_overhang()), which the
## scrolling area would otherwise clip.
const MARGIN := 16

var _column : VBoxContainer
# The last press on a card: a click, a long press or a drag.
var _press := CardPress.new(self)

# --- Lifecycle ---

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CardFrame.set_badge_margins(margin, MARGIN, card_scale())
	add_child(margin)
	_column = VBoxContainer.new()
	_column.name = "Column"
	_column.add_theme_constant_override(&"separation", CARD_SPACING)
	margin.add_child(_column)

# --- Content ---

## Adds a heading saying `text` to the column and returns it.
func add_heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", UiTheme.font_size(UiTheme.FontSize.HEADING))
	_column.add_child(label)
	return label

## Adds a row of `cards` (Card nodes not in the tree yet) to the column, that
## wraps onto more lines, and returns it.
func add_cards(cards: Array[Card]) -> HFlowContainer:
	var row := HFlowContainer.new()
	add_content(card_row(cards, row))
	return row

## Adds `node` to the column.
func add_content(node: Control) -> void:
	_column.add_child(node)

## Fills `row` (a Container) with `cards` (Card nodes not in the tree yet),
## each in a CardFrame at card_scale(), and returns it, for a row placed
## inside other content of this shelf. A press on its cards emits
## card_clicked or card_viewed (see the class comment).
func card_row(cards: Array[Card], row: Container) -> Container:
	for constant : StringName in [&"separation", &"h_separation", &"v_separation"]:
		row.add_theme_constant_override(constant, CARD_SPACING)
	# Passes the mouse wheel and touch drags on to the page, which scrolls.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for card in cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(CardFrame.create(card, card_scale()))
	row.gui_input.connect(_on_row_input.bind(row))
	return row

## Removes everything from the column.
func clear() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()

## Every card shown, in order.
func get_cards() -> Array[Card]:
	var cards : Array[Card] = []
	for node in _column.find_children("*", "", true, false):
		if node is CardFrame:
			cards.append_array(Card.get_child_cards(node))
	return cards

## The scale the cards are drawn at.
static func card_scale() -> float:
	return MOBILE_CARD_SCALE if MobileUi.enabled else CARD_SCALE

# --- Input ---

func _on_row_input(event: InputEvent, row: Container) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		_press.handle_button(button, CardFrame.get_card_at(row, button.position), card_clicked.emit, card_viewed.emit)
