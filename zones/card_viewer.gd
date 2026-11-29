## Shows cards enlarged in a dialog, so they can be read, on a phone too: every
## card in a pile (CardPile) when the player clicks it (show_pile()), or a
## card in the hand or in play with the cards attached to it when the player
## right-clicks or long-presses that card (show_card(), CardZone); doing so
## on an attached card shows it alone. GameOverDialog also shows its reward
## and deck cards in it, and UnlockDialog the unlocked cards, each hiding
## while it is open (show_card_from()). It shows a title, a note on how
## the cards are ordered and a grid of the cards. A pile's cards are listed in
## the order and with the note the pile gives (CardPile.get_view_cards(),
## get_view_note()); the draw pile hides its real order. It shows the cards
## as they were when opened. Clicking (or right-clicking, or long-pressing)
## one of several shown cards shows it alone, with its keywords.
##
## The cards are shown in a CardGrid, as large as fits in the grid's room, up
## to the largest scale, in as many columns as fit. When even the smallest
## scale doesn't fit them all, the grid scrolls. Elsewhere cards are shown at
## CARD_SCALE, up to 6 columns and one and a half rows; on a phone (MobileUi)
## they are enlarged further, a single card to MOBILE_MAX_CARD_SCALE.
##
## A single card comes with two columns of panels outside the dialog, one
## on each side, so the dialog stays centered. They explain, in panels,
## what the card shows, so a player can look it up, on a phone too:
## - Each ability, in one panel (AbilityText.get_explanation()): a sentence
##   saying what it does, then the keywords it uses that the sentence
##   doesn't spell out; a keyword both abilities use is explained for both.
## - The icons and stats of each shift on its face (Card.get_shown_icons(),
##   AbilityText.get_face_text()): damage, armor, thorns, statuses, on-hit
##   statuses, pierce, in the order they read down the card (the night's
##   reversed, as its column goes up). Each is explained once, for the first
##   shift showing it.
## - Its type (AbilityText.get_type_text()) and its life (Card.shows_life()),
##   in one panel, as both shifts share them. The monster's starting card
##   explains the monster in place of its type (AbilityText.get_monster_text()),
##   as it fights unlike the player's creatures. Off a phone the panel is
##   above the dialog, centered, as wide as both columns and the dialog
##   together up to HEAD_MAX_WIDTH, and the dialog
##   moves down so the two are centered together. On a phone that would
##   leave the card too little room (the single card fills the screen's
##   height), so it is at the top of the left column there.
## Each panel is on the side of the card where what it explains is, as the
## card face lays it out (CardFace): the day stat and icons on the left with
## the day ability on the right, the night stat and icons on the right with
## the night ability on the left (_face_on_left()). Like the card, each
## column has what the day shows at the top, from the top of the dialog's
## frame (with its title bar) down, and what the night shows at the bottom,
## up to the frame's bottom (get_frame_rect()).
## When they don't fit beside the dialog a column grows down to the screen's
## edge, then scrolls (by dragging on a phone). All panels are hidden with
## more cards (a whole pile would list nearly every keyword), and a column is
## hidden when it has nothing to explain.
##
## The columns and the panel above live in an overlay (CardViewerOverlay, a
## CanvasLayer above the game's layers, created on first use next to the
## dialog) over a transparent backdrop that covers the screen: any click
## outside the dialog closes it, on the backdrop, the panel above or a column
## (its panels and the space between them). On a column only a click does, a
## press and release less than CLICK_SLOP apart, so dragging it to scroll on
## a phone doesn't. That is done by hand instead
## of as a popup window, which would close on any press in a column and so
## never let it scroll. The overlay shows and hides with the dialog.
##
## Not exclusive, so it never blocks the game over dialog (only one exclusive
## dialog can be open at a time). It closes when the game ends. Its Close
## button and Escape close it too; it has no close button in its title bar.
## Its content is built in code, like GameOverDialog's.
class_name CardViewer extends AcceptDialog

## Emitted whenever it shows `cards`: when it opens, and when one of several
## shown cards is clicked to show it alone.
signal cards_shown(cards: Array[Card])

## Off a phone, how large every card is shown.
const CARD_SCALE := 1.5
## The most room the grid of cards takes: 6 columns of cards at CARD_SCALE,
## and as high as fits on screen, which shows a row and part of the next, so
## the player sees that the rest scrolls.
const GRID_SIZE := Vector2(1763.0, 688.0)
## On a phone: the rest of the dialog (title bar, note, button) fits around
## it in the 1920x1080 viewport. Cards are scaled between the two scales; the
## largest is a single card about as tall as the grid with its stat badges'
## room above and below it (CardGrid).
const MOBILE_GRID_SIZE := Vector2(1760.0, 720.0)
const MOBILE_MAX_CARD_SCALE := 1.95
const MOBILE_MIN_CARD_SCALE := 1.25
const EMPTY_TEXT := "No cards."
const TITLE_FORMAT := "%s (%d)"
## The note under a card shown with show_card() that has cards attached.
const ATTACHED_NOTE := "With its attached cards."
## The note under a creature shown with show_card() that is held back
## (Card.held_back), saying how to let it attack again (PlayArea): by a
## click, or a tap on a phone (MobileUi).
const HELD_NOTE := "Held back. It won't attack."
## Width of each column of panels beside the dialog. Wider on a phone, where
## the text is larger. Either fits beside a single card's dialog.
const KEYWORDS_WIDTH := 560.0
const MOBILE_KEYWORDS_WIDTH := 600.0
## Space between the dialog and a column, between a column and the screen's
## edges, and between two panels.
const KEYWORDS_GAP := 16.0
## Off a phone, the widest the type and life panel above the dialog gets, so
## its lines stay short enough to read.
const HEAD_MAX_WIDTH := 1000.0
const KEYWORD_SPACING := 8
## Each keyword panel looks like a window (UiTheme.window_style()), with a
## thinner border and less space inside.
const KEYWORD_BORDER_WIDTH := 1
const KEYWORD_PANEL_PADDING := 10.0
const MOBILE_KEYWORD_PANEL_PADDING := 16.0
## The overlay's canvas layer: above every layer of the game scene (the
## reveal display is 4), so its backdrop takes every click outside the dialog.
## The dialog, an embedded window, draws above every layer anyway.
const OVERLAY_LAYER := 5
## How far apart, in pixels, a press and release on a column can be and still
## count as a click that closes the dialog, not a drag that scrolls it.
const CLICK_SLOP := 12.0

var _note : Label
var _grid : CardGrid
# The overlay (see the class comment) with its columns, left and right of the
# dialog. Null until the dialog is first shown.
var _overlay : CanvasLayer
var _left : PanelColumn
var _right : PanelColumn
# The holder of the type and life panel above the dialog (Top), off a phone.
var _top : VBoxContainer
# Where the last press on a column was, for telling a click from a drag.
var _column_press := Vector2.INF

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
	_grid.card_viewed.connect(_on_card_clicked)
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
## by the cards attached to it, oldest first. A card attached to a creature
## has none, so it is shown alone, with its keywords. The monster's starting
## card is explained as the monster, with the cards its direct hit discards
## now (Combat.get_direct_hit_discards()).
func show_card(card: Card) -> void:
	var shown : Array[Card] = [card.create_copy()]
	for attached in card.get_attached_cards():
		shown.append(attached.create_copy())
	var notes := PackedStringArray()
	if card.held_back:
		notes.append(HELD_NOTE)
	if shown.size() > 1:
		notes.append(ATTACHED_NOTE)
	var discards := Combat.get_direct_hit_discards(card) if _is_monster(card) else 0
	_show(card.data.display_name, " ".join(notes), shown, discards)

## Shows `card` (show_card()) in place of `dialog`, which hides until this
## viewer closes and then comes back centered, as it was. For an exclusive
## dialog showing cards (GameOverDialog, UnlockDialog): no window outside it
## can open over it, and this viewer can't be a window inside it, since its
## overlay would then be drawn in that window's viewport, shifted and cut off
## by it, not over the screen (_create_overlay()).
func show_card_from(dialog: Window, card: Card) -> void:
	dialog.hide()
	show_card(card)
	visibility_changed.connect(func() -> void:
		if is_instance_valid(dialog):
			dialog.popup_centered(), CONNECT_ONE_SHOT)

# True if `card` is the monster's starting card: the creature in the
# monster's play area.
static func _is_monster(card: Card) -> bool:
	var play_area := card.get_play_area()
	return play_area != null and play_area.side == Side.Type.MONSTER \
			and card.data.type == CardData.Type.CREATURE

## The cards shown, in order.
func get_shown_cards() -> Array[Card]:
	return _grid.get_cards()

## The scale the cards are shown at.
func get_card_scale() -> float:
	return _grid.get_card_scale()

# Replaces the shown cards with `cards` (not yet in the tree) and opens the
# dialog, centered, with a single card's keywords beside it. A single
# monster's starting card has the `discards` of its direct hit (0 for any
# other card). The note is hidden when empty. Opening it plays the menu
# sound; showing other cards while it is open (a shown card clicked) doesn't.
func _show(p_title: String, note: String, cards: Array[Card], discards := 0) -> void:
	if not visible:
		Audio.play_sfx(Audio.Sfx.OPEN_MENU)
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
	_show_overlay(cards[0] if cards.size() == 1 else null, discards)
	cards_shown.emit(cards)

# One of several shown cards clicked or viewed: shows it alone, as it looks here, with
# its keywords. A single card shown is already alone.
func _on_card_clicked(card: Card) -> void:
	if get_shown_cards().size() > 1:
		_show(card.data.display_name, "", [card.create_copy()] as Array[Card])

# --- Explanations ---

## The ability of `shift` explained, as BBCode (AbilityText.get_explanation()),
## or "" while the column is hidden or the card has no ability there.
func get_shown_explanation(shift: Shift.Type) -> String:
	return "".join(_get_group_texts(not _face_on_left(shift), shift))

## The column left of the dialog (see the class comment), or null before the
## dialog was first shown.
func get_left_column() -> Control:
	return _left.scroll if _left != null else null

## The column right of the dialog, or null before the dialog was first shown.
func get_right_column() -> Control:
	return _right.scroll if _right != null else null

## The panel above the dialog, or null before the dialog was first shown.
func get_top_panel() -> Control:
	return _top

## What the single card's type and life panel explains, as BBCode: the type
## (AbilityText.get_type_text()), then the life if the card shows one. ""
## while more cards are shown.
func get_shown_head_text() -> String:
	if _left == null:
		return ""
	var texts := PanelColumn.get_holder_texts(_top) if _top.visible else _left.get_texts(_left.head)
	return texts[0] if not texts.is_empty() else ""

## What the card's face shows for `shift` explained, as BBCode
## (AbilityText.get_face_text()), top to bottom, or none while more cards are
## shown.
func get_shown_face_texts(shift: Shift.Type) -> PackedStringArray:
	return _get_group_texts(_face_on_left(shift), shift)

# True if the stat and icons of `shift` are explained in the left column, and
# so its ability's keywords in the right one: as on the card face, true for
# the day, false for the night.
static func _face_on_left(shift: Shift.Type) -> bool:
	return shift == Shift.Type.DAY

# The texts of the group of `shift` in the left or right column.
func _get_group_texts(left: bool, shift: Shift.Type) -> PackedStringArray:
	var column := _left if left else _right
	return column.get_texts(column.groups[shift]) if column != null else PackedStringArray()

# Shows the overlay with the dialog, and in it, for `card` (a single card;
# null with more cards), the panel above the dialog (off a phone) and the
# columns explaining it on both sides. `discards` is above 0 only for the
# monster's starting card (see _show()).
func _show_overlay(card: Card, discards: int) -> void:
	if _overlay == null:
		_create_overlay()
	_overlay.visible = true
	var screen := _right.scroll.get_viewport_rect().size
	var frame := get_frame_rect()
	var font_size := get_theme_font_size(&"normal_font_size", &"RichTextLabel")
	var max_width := MOBILE_KEYWORDS_WIDTH if MobileUi.enabled else KEYWORDS_WIDTH
	var head := PackedStringArray()
	var left_groups : Dictionary[Shift.Type, PackedStringArray] = {}
	var right_groups : Dictionary[Shift.Type, PackedStringArray] = {}
	if card != null:
		head.append(_get_head_text(card, discards, font_size))
		# Face icons explained so far: a repeat on the night row is skipped.
		var shown_icons : Array[AbilityText.FaceIcon] = []
		for shift : Shift.Type in Shift.Type.values():
			var face_groups := left_groups if _face_on_left(shift) else right_groups
			var ability_groups := right_groups if _face_on_left(shift) else left_groups
			var explanation := AbilityText.get_explanation(card.data, shift, font_size)
			ability_groups[shift] = PackedStringArray([explanation] if not explanation.is_empty() else [])
			var texts := PackedStringArray()
			for icon in card.get_shown_icons(shift):
				if icon in shown_icons:
					continue
				shown_icons.append(icon)
				texts.append(AbilityText.get_face_text(icon, font_size))
			# The night's stat and icons go up the card from its bottom edge:
			# listed top to bottom, as they read beside the card.
			if shift == Shift.Type.NIGHT:
				texts.reverse()
			face_groups[shift] = texts
	# Never past the screen's edge, should the dialog be wider than planned.
	var left_width := minf(max_width, frame.position.x - KEYWORDS_GAP * 2)
	var right_width := minf(max_width, screen.x - frame.end.x - KEYWORDS_GAP * 2)
	var on_top := not MobileUi.enabled
	var top_width := minf(HEAD_MAX_WIDTH, left_width + frame.size.x + right_width + KEYWORDS_GAP * 2)
	if _fill_holder(_top, head if on_top else PackedStringArray(), top_width):
		_top.reset_size()
		frame = _make_room_above(_top.size.y)
		_top.position = Vector2(frame.get_center().x - top_width / 2.0,
				frame.position.y - KEYWORDS_GAP - _top.size.y)
	_fill_column(_left, PackedStringArray() if on_top else head, left_groups,
			Rect2(frame.position.x - KEYWORDS_GAP - left_width, frame.position.y, left_width, frame.size.y))
	_fill_column(_right, PackedStringArray(), right_groups,
			Rect2(frame.end.x + KEYWORDS_GAP, frame.position.y, right_width, frame.size.y))

# `card`'s type explained (or the monster, for its starting card, when
# `discards` is above 0), then its life if it shows one, as one text: the
# life is the same in both shifts, so it goes with the type, not on a
# shift's row.
static func _get_head_text(card: Card, discards: int, font_size: int) -> String:
	var texts := PackedStringArray([AbilityText.get_monster_text(discards, font_size) if discards > 0
			else AbilityText.get_type_text(card.data.type, font_size)])
	if card.shows_life():
		texts.append(AbilityText.get_face_text(AbilityText.FaceIcon.LIFE, font_size))
	return AbilityText.EXPLANATION_SEPARATOR.join(texts)

# Moves the dialog down so that it and a panel `height` tall above it, with
# KEYWORDS_GAP between them, are centered together on the screen, staying
# on it. Returns the moved frame (get_frame_rect()).
func _make_room_above(height: float) -> Rect2:
	var frame := get_frame_rect()
	var screen := _top.get_viewport_rect().size
	var top := (screen.y - frame.size.y - height - KEYWORDS_GAP) / 2.0 + height + KEYWORDS_GAP
	top = minf(maxf(top, height + KEYWORDS_GAP * 2), screen.y - KEYWORDS_GAP - frame.size.y)
	position.y += roundi(top - frame.position.y)
	return get_frame_rect()

# Fills `column` with a panel for each text: `head` above the rest, then
# `groups`' day texts at the top and night texts at the bottom of `rect`. The
# column grows down past `rect` when they need more room, to the screen's
# edge, scrolling past that. Hidden without any text.
func _fill_column(column: PanelColumn, head: PackedStringArray,
		groups: Dictionary[Shift.Type, PackedStringArray], rect: Rect2) -> void:
	var any := _fill_holder(column.head, head, rect.size.x)
	for shift : Shift.Type in column.groups:
		any = _fill_holder(column.groups[shift], groups.get(shift, PackedStringArray()), rect.size.x) or any
	column.scroll.visible = any
	if not any:
		return
	var screen := column.scroll.get_viewport_rect().size
	var height := clampf(column.list.get_combined_minimum_size().y, rect.size.y,
			screen.y - rect.position.y - KEYWORDS_GAP)
	column.scroll.position = rect.position
	column.scroll.size = Vector2(rect.size.x, height)
	column.scroll.scroll_vertical = 0

# Replaces the panels in `holder` with one `width` wide for each of `texts`.
# Hidden when empty, so it leaves no gap. Returns true if it shows.
func _fill_holder(holder: VBoxContainer, texts: PackedStringArray, width: float) -> bool:
	for panel in holder.get_children():
		holder.remove_child(panel)
		panel.queue_free()
	for text in texts:
		holder.add_child(_create_keyword_panel(text, width))
	holder.visible = not texts.is_empty()
	return holder.visible

## The dialog's rect on screen as drawn, with its frame and title bar
## (UiTheme.frame_rect()).
func get_frame_rect() -> Rect2:
	return UiTheme.frame_rect(self)

# Creates the overlay next to the dialog: a backdrop over the whole screen
# that closes the dialog when clicked, and the panel above and the columns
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
	_left = PanelColumn.new("Left")
	_right = PanelColumn.new("Right")
	_top = VBoxContainer.new()
	_top.name = "Top"
	# Takes the clicks its panel passes on, which close the dialog.
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_top.visible = false
	_top.gui_input.connect(_on_column_input)
	_overlay.add_child(_top)
	for column : PanelColumn in [_left, _right]:
		_overlay.add_child(column.scroll)
		column.scroll.gui_input.connect(_on_column_input)
	get_parent().add_child(_overlay)

# Closes the dialog on a click on a column or the panel above, anywhere in
# it (its panels pass their input on to it), but not on a drag that scrolls
# a column.
func _on_column_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_column_press = button.global_position
	elif _column_press.distance_to(button.global_position) < CLICK_SLOP:
		_column_press = Vector2.INF
		hide()

# A panel `width` wide explaining an ability, a face icon or the card's type
# (`text`, BBCode).
func _create_keyword_panel(text: String, width: float) -> PanelContainer:
	var padding := MOBILE_KEYWORD_PANEL_PADDING if MobileUi.enabled else KEYWORD_PANEL_PADDING
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiTheme.window_style(padding, KEYWORD_BORDER_WIDTH))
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

## A column of panels beside the dialog: a scroll container holding a list
## (List) of a head (Head), the day group (Day), a spacer that pushes the
## night group (Night) to the column's bottom, and that group.
class PanelColumn extends RefCounted:
	var scroll : ScrollContainer
	var list : VBoxContainer
	var head : VBoxContainer
	var groups : Dictionary[Shift.Type, VBoxContainer] = {}

	func _init(column_name: String) -> void:
		scroll = ScrollContainer.new()
		scroll.name = column_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		# The list fills the column, so the spacer can push the night group down.
		list = VBoxContainer.new()
		list.name = "List"
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override(&"separation", KEYWORD_SPACING)
		scroll.add_child(list)
		head = _add_group("Head")
		groups[Shift.Type.DAY] = _add_group("Day")
		var spacer := Control.new()
		spacer.name = "Spacer"
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(spacer)
		groups[Shift.Type.NIGHT] = _add_group("Night")

	## The texts of the panels in `holder` (head or a group), while the column
	## shows.
	func get_texts(holder: VBoxContainer) -> PackedStringArray:
		return get_holder_texts(holder) if scroll.visible else PackedStringArray()

	## The texts of the panels in `holder`, a column's or the panel above.
	static func get_holder_texts(holder: VBoxContainer) -> PackedStringArray:
		var texts := PackedStringArray()
		for panel in holder.get_children():
			texts.append((panel.get_child(0) as RichTextLabel).text)
		return texts

	func _add_group(group_name: String) -> VBoxContainer:
		var group := VBoxContainer.new()
		group.name = group_name
		group.add_theme_constant_override(&"separation", KEYWORD_SPACING)
		list.add_child(group)
		return group
