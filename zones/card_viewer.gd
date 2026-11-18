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
## When it shows a single card, a column along its right side explains the
## keywords and icons the card's abilities use (AbilityText.get_keywords()),
## one panel each, so a player can look them up, on a phone too. The column
## takes KEYWORDS_WIDTH from the grid's room and scrolls when taller than the
## card. It is hidden with more cards (a whole pile would list nearly every
## keyword) and when the card has none.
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
## Width of the keyword column, right of the card. Wider on a phone, where
## the text is larger.
const KEYWORDS_WIDTH := 380.0
const MOBILE_KEYWORDS_WIDTH := 600.0
## Off a phone, the keyword column is never shorter than this, so the small
## card (CARD_SCALE) doesn't squeeze it; the dialog has the room. On a phone
## the card is taller than this anyway.
const KEYWORDS_MIN_HEIGHT := 560.0
## Space between two keyword panels.
const KEYWORD_SPACING := 8
## Each keyword panel: its background, border and the space inside it.
const KEYWORD_PANEL_COLOR := Color(0.16, 0.16, 0.19)
const KEYWORD_BORDER_COLOR := Color(0.38, 0.38, 0.44)
const KEYWORD_PANEL_PADDING := 10.0
const MOBILE_KEYWORD_PANEL_PADDING := 16.0

var _note : Label
var _grid : CardGrid
var _keywords : ScrollContainer
var _keyword_list : VBoxContainer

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
	var body := HBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override(&"separation", CardGrid.CARD_SPACING)
	content.add_child(body)
	_grid = CardGrid.new()
	_grid.name = "Scroll"
	body.add_child(_grid)
	_keywords = ScrollContainer.new()
	_keywords.name = "Keywords"
	_keywords.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_keywords)
	_keyword_list = VBoxContainer.new()
	_keyword_list.name = "List"
	_keyword_list.add_theme_constant_override(&"separation", KEYWORD_SPACING)
	_keywords.add_child(_keyword_list)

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

## The keywords explained, as BBCode (AbilityText.get_keywords()), in order.
func get_shown_keywords() -> PackedStringArray:
	var shown := PackedStringArray()
	if _keywords.visible:
		for panel in _keyword_list.get_children():
			shown.append((panel.get_child(0) as RichTextLabel).text)
	return shown

# Replaces the shown cards with `cards` (not yet in the tree) and opens the
# dialog. The note is hidden when empty.
func _show(p_title: String, note: String, cards: Array[Card]) -> void:
	title = p_title
	_note.text = note
	_note.visible = not note.is_empty()
	var keyword_width := _show_keywords(cards)
	var room := MOBILE_GRID_SIZE if MobileUi.enabled else GRID_SIZE
	if keyword_width > 0.0:
		room.x -= keyword_width + CardGrid.CARD_SPACING
	if MobileUi.enabled:
		_grid.show_cards(cards, room, MOBILE_MIN_CARD_SCALE, MOBILE_MAX_CARD_SCALE)
	else:
		_grid.show_cards(cards, room, CARD_SCALE, CARD_SCALE)
	_keywords.custom_minimum_size.y = maxf(_grid.custom_minimum_size.y, KEYWORDS_MIN_HEIGHT)
	# Shrinks to the new content: a popup only grows to fit on its own.
	reset_size()
	popup_centered()

# --- Keywords ---

# Explains the keywords of a single card's abilities right of the grid, one
# panel each. Returns the column's width, or 0 when it is hidden: with more
# than one card, or none to explain.
func _show_keywords(cards: Array[Card]) -> float:
	for panel in _keyword_list.get_children():
		_keyword_list.remove_child(panel)
		panel.queue_free()
	var keywords := PackedStringArray()
	if cards.size() == 1:
		var font_size := get_theme_font_size(&"normal_font_size", &"RichTextLabel")
		keywords = AbilityText.get_keywords([cards[0].data] as Array[CardData], font_size)
	_keywords.visible = not keywords.is_empty()
	if keywords.is_empty():
		return 0.0
	var width := MOBILE_KEYWORDS_WIDTH if MobileUi.enabled else KEYWORDS_WIDTH
	_keywords.custom_minimum_size.x = width
	for keyword in keywords:
		_keyword_list.add_child(_create_keyword_panel(keyword, width))
	return width

# A panel `width` wide explaining one keyword (`text`, BBCode).
func _create_keyword_panel(text: String, width: float) -> PanelContainer:
	var padding := MOBILE_KEYWORD_PANEL_PADDING if MobileUi.enabled else KEYWORD_PANEL_PADDING
	var style := StyleBoxFlat.new()
	style.bg_color = KEYWORD_PANEL_COLOR
	style.border_color = KEYWORD_BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(padding)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", style)
	# Passes drags on to the column, which scrolls by dragging on a phone.
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width - padding * 2
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.text = text
	panel.add_child(label)
	return panel
