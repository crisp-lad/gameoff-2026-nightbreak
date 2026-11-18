## Shows cards enlarged in a dialog, so they can be read, on a phone too: every
## card in a pile (CardPile) when the player clicks it (show_pile()), or a
## card in the hand or in play with the cards attached to it when the player
## clicks that card (show_card(), CardZone). It shows a title, a note on how
## the cards are ordered and a grid of the cards. A pile's cards are listed in
## the order and with the note the pile gives (CardPile.get_view_cards(),
## get_view_note()); the draw pile hides its real order. It shows the cards
## as they were when opened. Clicking one of several shown cards shows it
## alone, with its keywords, as clicking it on the board would.
##
## The cards are shown in a CardGrid, as large as fits in the grid's room, up
## to the largest scale, in as many columns as fit. When even the smallest
## scale doesn't fit them all, the grid scrolls. Elsewhere cards are shown at
## CARD_SCALE, up to 6 columns and 2 rows; on a phone (MobileUi) they are
## enlarged further, a single card to 3x.
##
## A single card comes with a column of panels explaining the keywords and
## icons its abilities use (AbilityText.get_keywords()), one panel each, so a
## player can look them up, on a phone too. The column is outside the dialog,
## right of it, so the dialog stays centered. Like the card, its day
## ability's keywords are at the top, from the top of the dialog's frame
## (with its title bar) down, and its night ability's at the bottom, up to the
## frame's bottom (get_frame_rect()); a keyword both use is in both. When
## they don't fit beside the dialog the column grows down to the screen's
## edge, then scrolls (by dragging on a phone). It is hidden with more cards
## (a whole pile would list nearly every keyword) and when the card has none.
## Mirroring it, a panel left of the dialog, top aligned with its frame,
## explains the single card's type (AbilityText.get_type_text()).
##
## The column and the type panel live in an overlay (CardViewerOverlay, a CanvasLayer above the
## game's layers, created on first use next to the dialog) over a transparent
## backdrop that covers the screen: a click on the backdrop, outside the
## dialog and the panels, closes the dialog. That is done by hand instead of
## as a popup window, which would close on a click in the column too and so
## never let it scroll. The overlay shows and hides with the dialog.
##
## Not exclusive, so it never blocks the game over dialog (only one exclusive
## dialog can be open at a time). It closes when the game ends. Its Close
## button and Escape close it too; it has no close button in its title bar.
## Its content is built in code, like GameOverDialog's.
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
## Width of the keyword column, right of the dialog, and of the type panel,
## left of it. Wider on a phone, where the text is larger. Either fits beside
## a single card's dialog.
const KEYWORDS_WIDTH := 380.0
const MOBILE_KEYWORDS_WIDTH := 600.0
## Space between the dialog and the keyword column or type panel, between them and
## the screen's edges, and between two keyword panels.
const KEYWORDS_GAP := 16.0
const KEYWORD_SPACING := 8
## Each keyword panel: its background, border and the space inside it.
const KEYWORD_PANEL_COLOR := Color(0.16, 0.16, 0.19)
const KEYWORD_BORDER_COLOR := Color(0.38, 0.38, 0.44)
const KEYWORD_PANEL_PADDING := 10.0
const MOBILE_KEYWORD_PANEL_PADDING := 16.0
## The overlay's canvas layer: above every layer of the game scene (the
## reveal display is 4), so its backdrop takes every click outside the dialog.
## The dialog, an embedded window, draws above every layer anyway.
const OVERLAY_LAYER := 5

var _note : Label
var _grid : CardGrid
# The overlay (see the class comment) and its keyword column, with the
# column's list and its groups of panels for each shift's ability. Null until
# the dialog is first shown.
var _overlay : CanvasLayer
var _keywords : ScrollContainer
var _keyword_list : VBoxContainer
var _keyword_groups : Dictionary[Shift.Type, VBoxContainer] = {}
# Holds the panel explaining the single card's type, left of the dialog.
var _card_type : Control

# --- Lifecycle ---

func _ready() -> void:
	exclusive = false
	# Clicks outside close it through the overlay's backdrop instead.
	popup_window = false
	# An empty close icon hides the title bar's close button, and with it the
	# spot that takes the click.
	add_theme_icon_override(&"close", ImageTexture.new())
	ok_button_text = "Close"
	EventBus.game_ended.connect(func(_result: GameResult.Type) -> void: hide())
	visibility_changed.connect(func() -> void:
		if _overlay != null:
			_overlay.visible = visible)
	_build_content()

func _exit_tree() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null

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
	_grid.card_clicked.connect(_on_card_clicked)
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
# dialog, centered, with a single card's keywords beside it. The note is
# hidden when empty.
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
	_show_overlay(cards[0].data if cards.size() == 1 else null)

# One of several shown cards clicked: shows it alone, as it looks here, with
# its keywords. A single card shown is already alone.
func _on_card_clicked(card: Card) -> void:
	if get_shown_cards().size() > 1:
		_show(card.data.display_name, "", [card.create_copy()] as Array[Card])

# --- Keywords ---

## The keywords explained for the ability of `shift`, as BBCode
## (AbilityText.get_keywords()), in order, or none while the column is hidden.
func get_shown_keywords(shift: Shift.Type) -> PackedStringArray:
	var shown := PackedStringArray()
	if _keywords != null and _keywords.visible:
		for panel in _keyword_groups[shift].get_children():
			shown.append((panel.get_child(0) as RichTextLabel).text)
	return shown

## The keyword column, outside the dialog (see the class comment), or null
## before the dialog was first shown.
func get_keyword_column() -> Control:
	return _keywords

## The single card's type explained, as BBCode (AbilityText.get_type_text()),
## or "" while more cards are shown.
func get_shown_type_text() -> String:
	if _card_type == null or not _card_type.visible:
		return ""
	return (_card_type.get_child(0).get_child(0) as RichTextLabel).text

## The panel explaining the single card's type, left of the dialog, or null
## before the dialog was first shown.
func get_type_panel() -> Control:
	return _card_type

# Shows the overlay with the dialog, and in it, for `data` (a single card;
# null with more cards), the panel explaining its type left of the dialog
# and the keyword column right of it (_show_keywords()).
func _show_overlay(data: CardData) -> void:
	if _overlay == null:
		_create_overlay()
	_overlay.visible = true
	var screen := _keywords.get_viewport_rect().size
	var frame := get_frame_rect()
	var font_size := get_theme_font_size(&"normal_font_size", &"RichTextLabel")
	var max_width := MOBILE_KEYWORDS_WIDTH if MobileUi.enabled else KEYWORDS_WIDTH
	_clear(_card_type)
	_card_type.visible = data != null
	if data != null:
		# Never past the screen's edge, should the dialog be wider than planned.
		var width := minf(max_width, frame.position.x - KEYWORDS_GAP * 2)
		_card_type.add_child(_create_keyword_panel(
				AbilityText.get_type_text(data.type, font_size), width))
		_card_type.position = Vector2(frame.position.x - KEYWORDS_GAP - width, frame.position.y)
		_card_type.size = Vector2(width, 0)
	var left := frame.end.x + KEYWORDS_GAP
	_show_keywords(data, Rect2(left, frame.position.y,
			minf(max_width, screen.x - left - KEYWORDS_GAP), frame.size.y), font_size)

# Fills the keyword column with `data`'s keywords, in `rect` (grown down when
# they need more room): its day ability's at the top, its night ability's at
# the bottom. No column without `data` or keywords.
func _show_keywords(data: CardData, rect: Rect2, font_size: int) -> void:
	var screen := _keywords.get_viewport_rect().size
	var width := rect.size.x
	var any := false
	for shift : Shift.Type in _keyword_groups:
		var group := _keyword_groups[shift]
		_clear(group)
		if data != null:
			for keyword in AbilityText.get_keywords(data, shift, font_size):
				group.add_child(_create_keyword_panel(keyword, width))
				any = true
	_keywords.visible = any
	if not any:
		return
	# As tall as the frame, so the night keywords end at its bottom, unless
	# they need more; then down to the screen's edge, scrolling past that.
	var height := clampf(_keyword_list.get_combined_minimum_size().y, rect.size.y,
			screen.y - rect.position.y - KEYWORDS_GAP)
	_keywords.position = rect.position
	_keywords.size = Vector2(width, height)
	_keywords.scroll_vertical = 0

# Frees every panel in `holder`.
func _clear(holder: Control) -> void:
	for panel in holder.get_children():
		holder.remove_child(panel)
		panel.queue_free()

## The dialog's rect on screen as drawn, with its frame and title bar: its
## position and size leave them out. The frame is the window's embedded
## border, grown past that rect by its expand margins.
func get_frame_rect() -> Rect2:
	var rect := Rect2(position, size)
	var border := get_theme_stylebox(&"embedded_border")
	if border is StyleBoxFlat:
		var flat := border as StyleBoxFlat
		rect = rect.grow_individual(flat.expand_margin_left, flat.expand_margin_top,
				flat.expand_margin_right, flat.expand_margin_bottom)
	elif border is StyleBoxTexture:
		var texture := border as StyleBoxTexture
		rect = rect.grow_individual(texture.expand_margin_left, texture.expand_margin_top,
				texture.expand_margin_right, texture.expand_margin_bottom)
	return rect

# Creates the overlay next to the dialog: a backdrop over the whole screen
# that closes the dialog when clicked, and the type panel and keyword column
# over it.
func _create_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "CardViewerOverlay"
	_overlay.layer = OVERLAY_LAYER
	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.pressed:
			hide())
	_overlay.add_child(backdrop)
	_card_type = VBoxContainer.new()
	_card_type.name = "CardType"
	_overlay.add_child(_card_type)
	_keywords = ScrollContainer.new()
	_keywords.name = "Keywords"
	_keywords.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_overlay.add_child(_keywords)
	# The list fills the column; a spacer between the groups pushes the night
	# group to its bottom.
	_keyword_list = VBoxContainer.new()
	_keyword_list.name = "List"
	_keyword_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_keyword_list.add_theme_constant_override(&"separation", KEYWORD_SPACING)
	_keywords.add_child(_keyword_list)
	var group_names : Dictionary[Shift.Type, String] = {Shift.Type.DAY: "Day", Shift.Type.NIGHT: "Night"}
	for shift in group_names:
		var group := VBoxContainer.new()
		group.name = group_names[shift]
		group.add_theme_constant_override(&"separation", KEYWORD_SPACING)
		_keyword_list.add_child(group)
		_keyword_groups[shift] = group
		if shift == Shift.Type.DAY:
			var spacer := Control.new()
			spacer.name = "Spacer"
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			spacer.mouse_filter = Control.MOUSE_FILTER_PASS
			_keyword_list.add_child(spacer)
	get_parent().add_child(_overlay)

# A panel `width` wide explaining one keyword or the card's type (`text`,
# BBCode).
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
	# Passes drags and the mouse wheel on to the column, which scrolls.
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
