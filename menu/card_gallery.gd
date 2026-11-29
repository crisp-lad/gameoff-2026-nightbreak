## The card gallery, opened from the main menu's Cards button (MainMenu):
## every player card (cards/pool) and every monster (monsters/pool) as the
## game draws them, in two tabs, grouped by rarity (CardData.of_rarity(),
## MonsterData.of_rarity()).
##
## On the Monsters tab each monster is shown with its deck: its name above
## one row of cards, its starting card then its deck cards, face up, styled
## as in a fight (Monster.style_starting_card(), style_deck_card()).
## Monsters sit side by side, wrapping, so a tier of small decks takes few
## rows; a deck longer than a page row (the boss's) wraps onto a second one.
## The Hide decks button, shown on that tab only, shows every monster's
## starting card alone instead, in one grid per rarity (`show_decks`).
##
## The scene holds a real ShiftToken, so the cards dim the ability of the
## shift that won't trigger and show their damage and armor icons as they do
## in the hand, and the background and border follow the shift. The Shift
## button, or a click or tap on the token's icon, toggles it.
##
## A click or tap on a card (a long press on a phone, a right-click on a
## desktop) opens it in a CardViewer, with its keywords explained. The pages
## scroll by dragging on a touch screen, so a card only opens on a press
## that doesn't move (CardPress), never at the end of a drag. Back or Escape
## goes back to the main menu.
##
## On a phone (MobileUi) the cards are larger (MOBILE_CARD_SCALE), the
## buttons are a window's button height (UiTheme.button_size()) and the text
## takes the theme's phone sizes. The layout is built in code, like the
## credits' roll (Credits).
class_name CardGallery extends Control

const SCENE_PATH := "res://menu/card_gallery.tscn"
## How large the cards are drawn: nine fit in a page row off a phone, seven
## on one.
const CARD_SCALE := 1.0
const MOBILE_CARD_SCALE := 1.25
const CARD_SPACING := 16
## Space between two monsters side by side.
const MONSTER_SPACING := 48
## Space around the screen's edges and between the top bar and the tabs.
const MARGIN := 16
## The width a page row of cards has: the screen less the margins around the
## tabs and the page, and the scroll bar.
const ROW_WIDTH := 1820.0
## How large the shift token's icon is drawn, and the room it takes at the
## end of the top bar.
const TOKEN_SCALE := 0.5
const TOKEN_ROOM := Vector2(96.0, 64.0)
## The Monsters tab's index.
const MONSTERS_TAB := 1
const HINT_TEXT := "Click a card to read it."
const MOBILE_HINT_TEXT := "Tap a card to read it."

## The shift token the cards follow. Set in the scene.
@export var shift_token : ShiftToken

## True to show each monster's deck beside it, false to show only the
## monsters' starting cards. Rebuilds the Monsters tab.
var show_decks := true:
	set(value):
		show_decks = value
		if is_node_ready():
			_fill_monsters()

## One scrolling page per tab, in tab order (Player, Monsters). Built in
## _ready().
var pages : Array[ScrollContainer] = []
var back_button : Button
var shift_button : Button
var decks_button : Button
var viewer : CardViewer

var _tabs : TabContainer
var _monsters : VBoxContainer
# The last press on a card: a click, a long press or a drag.
var _press := CardPress.new(self)
var _leaving := false

# --- Lifecycle ---

# Runs when the scene is created, before any of its UI is set up.
func _init() -> void:
	UiTheme.apply()

func _ready() -> void:
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	layout.add_theme_constant_override(&"separation", MARGIN)
	add_child(layout)
	layout.add_child(_build_top_bar())
	_tabs = TabContainer.new()
	_tabs.name = "Tabs"
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tab_changed.connect(func(_tab: int) -> void: _update_buttons())
	layout.add_child(_tabs)
	_fill_player(_add_page("Player"))
	_monsters = _add_page("Monsters")
	_fill_monsters()
	viewer = CardViewer.new()
	viewer.name = "CardViewer"
	viewer.unresizable = true
	add_child(viewer)
	shift_token.scale = Vector2.ONE * TOKEN_SCALE
	shift_token.pressed.connect(shift_token.toggle)
	EventBus.shifted.connect(func(_shift: Shift.Type) -> void: _update_buttons())
	_update_buttons()

# --- Navigation ---

## Opens the gallery in place of the current scene.
static func open(tree: SceneTree) -> void:
	tree.change_scene_to_file(SCENE_PATH)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()

func _go_back() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(MainMenu.SCENE_PATH)

# --- Top bar ---

func _build_top_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.name = "TopBar"
	bar.add_theme_constant_override(&"separation", MARGIN * 2)
	back_button = _add_button(bar, "BackButton", _go_back)
	back_button.text = "Back"
	var title := Label.new()
	title.text = "Cards"
	title.add_theme_font_size_override(&"font_size", UiTheme.font_size(UiTheme.FontSize.HEADING))
	bar.add_child(title)
	shift_button = _add_button(bar, "ShiftButton", shift_token.toggle)
	decks_button = _add_button(bar, "DecksButton", func() -> void: show_decks = not show_decks)
	var hint := Label.new()
	hint.text = MOBILE_HINT_TEXT if MobileUi.enabled else HINT_TEXT
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(hint)
	# Room for the token's icon, which is a Node2D and so can't sit in the
	# bar itself: it follows the room's centre.
	var token_room := Control.new()
	token_room.custom_minimum_size = TOKEN_ROOM
	token_room.item_rect_changed.connect(func() -> void:
		shift_token.position = token_room.global_position + token_room.size / 2.0)
	bar.add_child(token_room)
	return bar

# Adds a button named `button_name` to `bar` that calls `on_pressed`, tall
# enough to tap on a phone.
static func _add_button(bar: HBoxContainer, button_name: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.custom_minimum_size.y = UiTheme.button_size().y
	button.pressed.connect(on_pressed)
	Audio.bind_button(button)
	bar.add_child(button)
	return button

# Shows the shift the Shift button goes to, and the Decks button on the
# Monsters tab only, saying what it does.
func _update_buttons() -> void:
	shift_button.text = "Shift to night" if shift_token.is_day else "Shift to day"
	decks_button.text = "Hide decks" if show_decks else "Show decks"
	decks_button.visible = _tabs.current_tab == MONSTERS_TAB

# --- Pages ---

# Adds a tab named `tab_name` with a scrolling page and returns the page's
# column, which its rows go in.
func _add_page(tab_name: String) -> VBoxContainer:
	var page := ScrollContainer.new()
	page.name = tab_name
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(page)
	pages.append(page)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side : StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	page.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", CARD_SPACING)
	margin.add_child(column)
	return column

func _fill_player(column: VBoxContainer) -> void:
	var cards := RandomDeckBuilder.load_card_pool(RandomDeckBuilder.CARD_DIR)
	for rarity : CardData.Rarity in CardData.Rarity.values():
		var tier := CardData.of_rarity(cards, rarity)
		if tier.is_empty():
			continue
		column.add_child(_heading(rarity, tier.size(), "cards"))
		var shown : Array[Card] = []
		shown.assign(tier.map(Card.create))
		column.add_child(_card_row(shown, HFlowContainer.new()))

# Fills the Monsters tab, with or without decks (show_decks), in place of
# what it showed.
func _fill_monsters() -> void:
	for child in _monsters.get_children():
		_monsters.remove_child(child)
		child.queue_free()
	var pool := MonsterData.load_all(Run.MONSTER_DIR)
	for rarity : CardData.Rarity in CardData.Rarity.values():
		var tier := MonsterData.of_rarity(pool, rarity)
		if tier.is_empty():
			continue
		_monsters.add_child(_heading(rarity, tier.size(), "monsters"))
		if not show_decks:
			var starting : Array[Card] = []
			starting.assign(tier.map(func(monster: MonsterData) -> Card:
				return _create_starting_card(monster)))
			_monsters.add_child(_card_row(starting, HFlowContainer.new()))
			continue
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation", MONSTER_SPACING)
		flow.add_theme_constant_override(&"v_separation", CARD_SPACING)
		_monsters.add_child(flow)
		for monster in tier:
			flow.add_child(_monster_block(monster))
	_update_buttons()

# A tier's heading, e.g. "COMMON: 32 cards".
static func _heading(rarity: CardData.Rarity, count: int, noun: String) -> Label:
	var label := Label.new()
	label.text = "%s: %d %s" % [CardData.Rarity.keys()[rarity], count, noun]
	label.add_theme_font_size_override(&"font_size", UiTheme.font_size(UiTheme.FontSize.HEADING))
	return label

static func _create_starting_card(monster: MonsterData) -> Card:
	var card := Card.create(monster.starting_card)
	Monster.style_starting_card(card)
	return card

# `monster`'s name and deck size above its starting card and its deck cards
# in one row, styled as in a fight.
func _monster_block(monster: MonsterData) -> VBoxContainer:
	var block := VBoxContainer.new()
	var label := Label.new()
	label.text = "%s, deck of %d" % [monster.starting_card.display_name, monster.deck.size()]
	block.add_child(label)
	var cards : Array[Card] = [_create_starting_card(monster)]
	for data in monster.deck:
		var card := Card.create(data)
		Monster.style_deck_card(card)
		cards.append(card)
	var row := HFlowContainer.new()
	# As wide as its cards, up to a page row, so it sits beside other
	# monsters but wraps a deck too long for the page (the boss).
	var card_width := cards[0].size.x * _card_scale() + CARD_SPACING
	var across := mini(cards.size(), floori((ROW_WIDTH + CARD_SPACING) / card_width))
	row.custom_minimum_size.x = across * card_width - CARD_SPACING
	block.add_child(_card_row(cards, row))
	return block

# Fills `row` (a Container) with `cards` (Card nodes not in the tree yet),
# each in a CardFrame, and returns it. The cards ignore the mouse: the row
# opens the one pressed (_on_row_input()).
func _card_row(cards: Array[Card], row: Container) -> Container:
	for constant : StringName in [&"separation", &"h_separation", &"v_separation"]:
		row.add_theme_constant_override(constant, CARD_SPACING)
	# Passes the mouse wheel and touch drags on to the page, which scrolls.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for card in cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(CardFrame.create(card, _card_scale()))
	row.gui_input.connect(_on_row_input.bind(row))
	return row

static func _card_scale() -> float:
	return MOBILE_CARD_SCALE if MobileUi.enabled else CARD_SCALE

## Every card shown on `page`, in order.
static func get_cards(page: ScrollContainer) -> Array[Card]:
	var cards : Array[Card] = []
	for node in page.find_children("*", "", true, false):
		if node is CardFrame:
			cards.append_array(Card.get_child_cards(node))
	return cards

# --- Viewing ---

# A click, a long press or a right-click on a card opens it (see the class
# comment).
func _on_row_input(event: InputEvent, row: Container) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		_press.handle_button(button, CardFrame.get_card_at(row, button.position), viewer.show_card, viewer.show_card)
