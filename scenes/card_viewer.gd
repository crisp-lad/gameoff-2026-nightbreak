## Shows cards enlarged in a dialog, so they can be read, on a phone too: every
## card in a pile (CardPile) when the player clicks it (show_pile()), or a
## card in the hand or in play with the cards attached to it when the player
## clicks that card (show_card(), CardZone). It shows a title, a note on how
## the cards are ordered and a grid of the cards. A pile's cards are listed in
## the order and with the note the pile gives (CardPile.get_view_cards(),
## get_view_note()); the draw pile hides its real order. It shows the cards
## as they were when opened.
##
## The cards are shown in a CardGrid, as large as fits in the grid's room, up
## to the largest scale, in as many columns as fit. When even the smallest
## scale doesn't fit them all, the grid scrolls. Elsewhere cards are shown at
## CARD_SCALE, up to 6 columns and 2 rows; on a phone (MobileUi) they are
## enlarged further, a single card to 3x.
##
## Not exclusive, so it never blocks the game over dialog (only one exclusive
## dialog can be open at a time). It closes when the game ends, and as a popup
## window (popup_window) when the player clicks outside it. Its Close button
## and Escape close it too; it has no close button in its title bar. Its
## content is built in code, like GameOverDialog's.
class_name CardViewer extends AcceptDialog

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
var _grid : CardGrid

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
	content.add_theme_constant_override(&"separation", CardGrid.CARD_SPACING)
	add_child(content)
	_note = Label.new()
	_note.name = "Note"
	content.add_child(_note)
	_grid = CardGrid.new()
	_grid.name = "Scroll"
	content.add_child(_grid)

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
	return _grid.get_cards()

## The scale the cards are shown at.
func get_card_scale() -> float:
	return _grid.get_card_scale()

# Replaces the shown cards with `cards` (not yet in the tree) and opens the
# dialog. The note is hidden when empty.
func _show(p_title: String, note: String, cards: Array[Card]) -> void:
	title = p_title
	_note.text = note
	_note.visible = not note.is_empty()
	if MobileUi.enabled:
		_grid.show_cards(cards, MOBILE_GRID_SIZE, MOBILE_MIN_CARD_SCALE, MOBILE_MAX_CARD_SCALE)
	else:
		_grid.show_cards(cards, GRID_SIZE, CARD_SCALE, CARD_SCALE)
	# Shrinks to the new content: a popup only grows to fit on its own.
	reset_size()
	popup_centered()
