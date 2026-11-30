## The card gallery, opened from the main menu's Cards button (MainMenu):
## every player card (cards/pool) and every monster (monsters/pool) as the
## game draws them, in two tabs, grouped by rarity (CardData.of_rarity(),
## MonsterData.of_rarity()).
##
## The Player tab shows the cards of unlocks not reached yet (Progress,
## Unlock) last, faded, under what unlocks them, so the player sees what
## they can earn.
##
## On the Monsters tab each monster is shown with its deck: its name above
## one row of cards, its starting card then its deck cards, face up, styled
## as in a fight (Monster.style_starting_card(), style_deck_card()).
## Monsters sit side by side, wrapping, so a tier of small decks takes few
## rows; a deck longer than a page row (the boss's) wraps onto a second one.
## The Hide decks button, shown on that tab only, shows every monster's
## starting card alone instead, in one grid per rarity (`show_decks`).
##
## A monster the player hasn't fought yet (Progress.has_fought()) shows as one
## face-down card with the monster deck's back (Monster.style_deck_card()),
## under NOT_FOUGHT_TEXT, with or without decks: the player sees how many
## monsters each rarity holds, but not what they are or how large their
## decks are. It doesn't open in the viewer, which would show its face.
##
## The scene holds a real ShiftToken, so the cards dim the ability of the
## shift that won't trigger and show their damage and armor icons as they do
## in the hand, and the background and border follow the shift. The Shift
## button, or a click or tap on the token's icon, toggles it. Its grass
## stays still (ShiftToken.grass_motion).
##
## A click or tap on a card (a long press on a phone, a right-click on a
## desktop) opens it in a CardViewer, with its keywords explained. The pages
## scroll by dragging on a touch screen, so a card only opens on a press
## that doesn't move (CardPress), never at the end of a drag. Back or Escape
## goes back to the main menu.
##
## Each tab is a CardShelf, under a ScreenBar: the top bar, the pages, their
## scrolling and the presses on cards are shared with the other menu screens
## that show cards. On a phone (MobileUi) the cards are larger
## (CardShelf.MOBILE_CARD_SCALE), the buttons are a window's button height
## (UiTheme.button_size()) and the text takes the theme's phone sizes. The
## layout is built in code, like the credits' roll (Credits).
class_name CardGallery extends Control

const SCENE_PATH := "res://menu/card_gallery.tscn"
## Space between two monsters side by side.
const MONSTER_SPACING := 48
## The width a page row of cards has: the screen less the margins around the
## tabs and the page, and the scroll bar. Nine cards fit in it off a phone,
## seven on one.
const ROW_WIDTH := 1820.0
## The Monsters tab's index.
const MONSTERS_TAB := 1
const HINT_TEXT := "Click a card to read it."
## The heading of a locked unlock's cards, with its condition
## (Unlock.get_condition_text()).
const LOCKED_TEXT := "LOCKED: %s to unlock"
const MOBILE_HINT_TEXT := "Tap a card to read it."
## Above a monster not fought yet, in place of its name.
const NOT_FOUGHT_TEXT := "Not fought yet"

## The shift token the cards follow. Set in the scene.
@export var shift_token : ShiftToken

## True to show each monster's deck beside it, false to show only the
## monsters' starting cards. Rebuilds the Monsters tab.
var show_decks := true:
	set(value):
		show_decks = value
		if is_node_ready():
			_fill_monsters()

## One page per tab, in tab order (Player, Monsters). Built in _ready().
var pages : Array[CardShelf] = []
var bar : ScreenBar
var decks_button : Button
var viewer : CardViewer

var _tabs : TabContainer

# --- Lifecycle ---

# Runs when the scene is created, before any of its UI is set up.
func _init() -> void:
	UiTheme.apply()

func _ready() -> void:
	bar = ScreenBar.new("Card Gallery", MOBILE_HINT_TEXT if MobileUi.enabled else HINT_TEXT, shift_token)
	decks_button = bar.add_button("DecksButton", func() -> void: show_decks = not show_decks)
	var layout := bar.add_to(self)
	_tabs = TabContainer.new()
	_tabs.name = "Tabs"
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tab_changed.connect(func(_tab: int) -> void: _update_decks_button())
	layout.add_child(_tabs)
	viewer = CardViewer.new()
	viewer.name = "CardViewer"
	viewer.unresizable = true
	add_child(viewer)
	_fill_player(_add_page("Player"))
	_add_page("Monsters")
	_fill_monsters()

# --- Navigation ---

## Opens the gallery in place of the current scene.
static func open(tree: SceneTree) -> void:
	tree.change_scene_to_file(SCENE_PATH)

# Shows the Decks button on the Monsters tab only, saying what it does.
func _update_decks_button() -> void:
	decks_button.text = "Hide decks" if show_decks else "Show decks"
	decks_button.visible = _tabs.current_tab == MONSTERS_TAB

# --- Pages ---

# Adds a tab named `tab_name` with its page, whose cards open in the viewer
# on a click as on a long press, and returns the page.
func _add_page(tab_name: String) -> CardShelf:
	var page := CardShelf.new()
	page.name = tab_name
	page.card_clicked.connect(_view)
	page.card_viewed.connect(_view)
	_tabs.add_child(page)
	pages.append(page)
	return page

# Opens `card` in the viewer, unless it is face down (a monster not fought).
func _view(card: Card) -> void:
	if card.revealed:
		viewer.show_card(card)

func _fill_player(page: CardShelf) -> void:
	var cards := Progress.get_available(StartingDeck.load_card_pool(StartingDeck.CARD_DIR))
	for rarity : CardData.Rarity in CardData.Rarity.values():
		var tier := CardData.of_rarity(cards, rarity)
		if tier.is_empty():
			continue
		page.add_heading(_heading(rarity, tier.size(), "cards"))
		var shown : Array[Card] = []
		shown.assign(tier.map(Card.create))
		page.add_cards(shown)
	for unlock in Progress.get_locked_card_unlocks():
		page.add_heading(LOCKED_TEXT % unlock.get_condition_text())
		var locked : Array[Card] = []
		locked.assign(unlock.cards.map(Card.create))
		for card in locked:
			card.modulate = GameOverDialog.FADED_MODULATE
		page.add_cards(locked)

# Fills the Monsters tab, with or without decks (show_decks), in place of
# what it showed.
func _fill_monsters() -> void:
	var page := pages[MONSTERS_TAB]
	page.clear()
	var pool := MonsterData.load_all(Run.MONSTER_DIR)
	for rarity : CardData.Rarity in CardData.Rarity.values():
		var tier := MonsterData.of_rarity(pool, rarity)
		if tier.is_empty():
			continue
		page.add_heading(_heading(rarity, tier.size(), "monsters"))
		if not show_decks:
			var starting : Array[Card] = []
			starting.assign(tier.map(func(monster: MonsterData) -> Card:
				return _create_starting_card(monster) if Progress.has_fought(monster) \
						else _create_hidden_card(monster)))
			page.add_cards(starting)
			continue
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation", MONSTER_SPACING)
		flow.add_theme_constant_override(&"v_separation", CardShelf.CARD_SPACING)
		page.add_content(flow)
		for monster in tier:
			flow.add_child(_monster_block(page, monster))
	_update_decks_button()

# A tier's heading, e.g. "COMMON: 32 cards".
static func _heading(rarity: CardData.Rarity, count: int, noun: String) -> String:
	return "%s: %d %s" % [CardData.Rarity.keys()[rarity], count, noun]

static func _create_starting_card(monster: MonsterData) -> Card:
	var card := Card.create(monster.starting_card)
	Monster.style_starting_card(card)
	return card

# `monster` not fought yet: its starting card face down, with the monster
# deck's back.
static func _create_hidden_card(monster: MonsterData) -> Card:
	var card := Card.create(monster.starting_card)
	Monster.style_deck_card(card)
	card.revealed = false
	return card

# `monster`'s name and deck size above its starting card and its deck cards
# in one row of `page`, styled as in a fight. A monster not fought yet shows
# NOT_FOUGHT_TEXT above one face-down card instead.
static func _monster_block(page: CardShelf, monster: MonsterData) -> VBoxContainer:
	var block := VBoxContainer.new()
	var label := Label.new()
	block.add_child(label)
	if not Progress.has_fought(monster):
		label.text = NOT_FOUGHT_TEXT
		block.add_child(page.card_row([_create_hidden_card(monster)] as Array[Card], HBoxContainer.new()))
		return block
	label.text = "%s, deck of %d" % [monster.starting_card.display_name, monster.deck.size()]
	var cards : Array[Card] = [_create_starting_card(monster)]
	for data in monster.deck:
		var card := Card.create(data)
		Monster.style_deck_card(card)
		cards.append(card)
	var row := HFlowContainer.new()
	# As wide as its cards, up to a page row, so it sits beside other
	# monsters but wraps a deck too long for the page (the boss).
	var card_width := cards[0].size.x * CardShelf.card_scale() + CardShelf.CARD_SPACING
	var across := mini(cards.size(), floori((ROW_WIDTH + CardShelf.CARD_SPACING) / card_width))
	row.custom_minimum_size.x = across * card_width - CardShelf.CARD_SPACING
	block.add_child(page.card_row(cards, row))
	return block
