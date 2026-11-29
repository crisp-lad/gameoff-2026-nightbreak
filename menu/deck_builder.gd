## The deck builder, where the player builds their starting deck for a new
## run once it is unlocked (Progress, Unlock.Feature.DECK_BUILDER).
## RunManager.open_new_run() opens it for every new run: from the main
## menu, the pause menu and the game over dialog after a loss, whose
## buttons all say New Game (MainMenu.NEW_GAME_TEXT).
##
## It first asks (`question`): Build Deck closes the question and leaves the
## player in the builder (so does closing it), Random Deck starts the run
## with a random deck at once (RunManager.open_run()).
##
## The left side shows every card the player may add (StartingDeck: the
## cards of StartingDeck.RARITY they can get, Progress.get_available()), one
## tab per card type (`shelves`, each a CardShelf), each tab's title saying
## how many of its type the deck holds, out of how many it may. A click or
## tap on one adds a copy to the deck, within StartingDeck's rules
## (StartingDeck.refusal()): StartingDeck.deck_size() cards, at most
## StartingDeck.MAX_COPIES of a card and the random deck's shape
## (StartingDeck.TYPE_COUNTS), both until the player has defeated the boss
## (Unlock.Feature.FREE_DECK, `free_deck`). The note under the count
## says these rules. A card that can't be added is faded, and a click on it
## says why in the status. The right side shows the deck (`deck_grid`,
## sorted like a draw pile, Deck.sorted_for_view()); a click or tap on one
## of its cards takes it out.
## A right-click, or a long press on a phone, on any card shows it large in
## `viewer`, with its keywords.
##
## Under the deck: Fill adds random cards up to a whole deck within the rules
## (StartingDeck.fill_random(), keeping the player's), Clear empties it, and
## Start, enabled once the deck is whole (StartingDeck.is_complete()),
## starts the run with it (RunManager.open_run()). Until then the status
## says how many cards are missing. Back or Escape goes back to the main
## menu without starting a run, so a saved run is kept (ScreenBar).
##
## Like the card gallery (CardGallery), it is built in code from the parts of
## the menu screens that show cards (ScreenBar, CardShelf), with a real
## ShiftToken the cards follow, and sized for a phone too (MobileUi).
class_name DeckBuilder extends Control

const SCENE_PATH := "res://menu/deck_builder.tscn"
const TITLE := "Build Your Deck"
const QUESTION_TITLE := MainMenu.NEW_GAME_TEXT
const QUESTION_TEXT := "Build your starting deck from common cards, or start with a random deck?"
const BUILD_TEXT := "Build Deck"
const RANDOM_TEXT := "Random Deck"
const HINT_TEXT := "Click a card to add it, right-click to read it."
const MOBILE_HINT_TEXT := "Tap a card to add it, long-press to read it."
const TAB_NAMES : Dictionary[CardData.Type, String] = {
	CardData.Type.CREATURE: "Creatures",
	CardData.Type.MODIFIER: "Modifiers",
	CardData.Type.INSTANCE: "Instances",
}
const COUNT_TEXT := "Your deck: %d/%d"
const EMPTY_TEXT := "Add cards from the left, or Fill to add random ones."
const MISSING_TEXT := "Add %d more cards to start."
const MISSING_ONE_TEXT := "Add 1 more card to start."
const READY_TEXT := "Your deck is ready."
## The rules note: in the random deck's shape, or with it lifted.
const RULES_TEXT := "%d creatures, %d modifiers and %d instances, at most %d copies of a card."
const FREE_RULES_TEXT := "Any %d common cards, as many copies as you like."
## A tab's title: its type, with the deck's cards of it out of the most it
## may hold, or with the shape lifted, only how many it holds.
const TAB_TEXT := "%s %d/%d"
const FREE_TAB_TEXT := "%s (%d)"
## Why a card can't be added (StartingDeck.refusal()).
const REFUSAL_TEXTS : Dictionary[StartingDeck.Refusal, String] = {
	StartingDeck.Refusal.RARITY: "Only common cards can be added.",
	StartingDeck.Refusal.FULL: "Your deck is full. Take a card out first.",
	StartingDeck.Refusal.COPIES: "You have %d copies of %s already.",
	StartingDeck.Refusal.TYPE: "Your deck has %d %s already.",
}
## Space between the screen's parts, as around them (ScreenBar).
const MARGIN := ScreenBar.MARGIN
## The room the deck's cards take (CardGrid), DECK_PADDING around them, and
## their scales: five columns of two rows.
const DECK_GRID_SIZE := Vector2(740.0, 520.0)
const DECK_MIN_SCALE := 0.5
const DECK_MAX_SCALE := 0.8
const DECK_PADDING := 8

## The shift token the cards follow. Set in the scene.
@export var shift_token : ShiftToken

## The deck being built, in the order the cards were added.
var deck : Array[CardData] = []
## Whether the deck may hold any types and copies (Unlock.Feature.FREE_DECK),
## read as the builder opens.
var free_deck := false
var bar : ScreenBar
## The page of the cards the player may add, for each card type.
var shelves : Dictionary[CardData.Type, CardShelf] = {}
var deck_grid : CardGrid
var fill_button : Button
var clear_button : Button
var start_button : Button
var question : ConfirmationDialog
var viewer : CardViewer

var _tabs : TabContainer
var _count_label : Label
var _status_label : Label

# --- Lifecycle ---

# Runs when the scene is created, before any of its UI is set up.
func _init() -> void:
	UiTheme.apply()

func _ready() -> void:
	free_deck = Progress.has_feature(Unlock.Feature.FREE_DECK)
	Audio.play_music(Audio.Music.MAIN)
	viewer = CardViewer.new()
	viewer.name = "CardViewer"
	viewer.unresizable = true
	add_child(viewer)
	bar = ScreenBar.new(TITLE, MOBILE_HINT_TEXT if MobileUi.enabled else HINT_TEXT, shift_token)
	var layout := bar.add_to(self)
	var body := HBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", MARGIN)
	layout.add_child(body)
	body.add_child(_build_shelves())
	body.add_child(_build_deck_panel())
	_update_deck()
	_ask()

## Opens the deck builder in place of the current scene.
static func open(tree: SceneTree) -> void:
	tree.change_scene_to_file(SCENE_PATH)

# --- Question ---

func _ask() -> void:
	question = ConfirmationDialog.new()
	question.name = "Question"
	question.dialog_text = QUESTION_TEXT
	question.ok_button_text = BUILD_TEXT
	question.cancel_button_text = RANDOM_TEXT
	question.title = QUESTION_TITLE
	question.unresizable = true
	add_child(question)
	for button : Button in [question.get_ok_button(), question.get_cancel_button()]:
		Audio.bind_button(button)
	# Only the button starts a random run: closing the question stays here.
	question.get_cancel_button().pressed.connect(func() -> void: RunManager.open_run())
	question.popup_centered()

# --- Cards to add ---

func _build_shelves() -> TabContainer:
	_tabs = TabContainer.new()
	_tabs.name = "Tabs"
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var choices : Array[CardData] = []
	choices.assign(StartingDeck.load_available_pool().filter(
			func(card: CardData) -> bool: return card.rarity == StartingDeck.RARITY))
	choices = Deck.sorted_for_view(choices)
	for type : CardData.Type in TAB_NAMES:
		var shelf := CardShelf.new()
		shelf.name = TAB_NAMES[type]
		shelf.card_clicked.connect(func(card: Card) -> void: add_card(card.data))
		shelf.card_viewed.connect(viewer.show_card)
		var cards : Array[Card] = []
		for data in choices:
			if data.type == type:
				cards.append(Card.create(data))
		shelf.add_cards(cards)
		_tabs.add_child(shelf)
		shelves[type] = shelf
	return _tabs

## Adds a copy of `data` to the deck, with the select sound, if the rules
## allow it (StartingDeck.refusal()); else the status says why not.
func add_card(data: CardData) -> void:
	var refusal := StartingDeck.refusal(deck, data, free_deck)
	if refusal == StartingDeck.Refusal.NONE:
		Audio.play_sfx(Audio.Sfx.CARD_SELECT)
		deck.append(data)
		_update_deck()
		return
	var text := REFUSAL_TEXTS[refusal]
	match refusal:
		StartingDeck.Refusal.COPIES:
			text = text % [StartingDeck.MAX_COPIES, data.display_name]
		StartingDeck.Refusal.TYPE:
			text = text % [StartingDeck.TYPE_COUNTS[data.type], TAB_NAMES[data.type].to_lower()]
	_status_label.text = text

# Shows each tab's count in its title, and fades the cards that can't be
# added.
func _update_shelves() -> void:
	for type : CardData.Type in shelves:
		var count := StartingDeck.count_of_type(deck, type)
		_tabs.set_tab_title(shelves[type].get_index(), FREE_TAB_TEXT % [TAB_NAMES[type], count] if free_deck
				else TAB_TEXT % [TAB_NAMES[type], count, StartingDeck.TYPE_COUNTS[type]])
		for card in shelves[type].get_cards():
			var allowed := StartingDeck.refusal(deck, card.data, free_deck) == StartingDeck.Refusal.NONE
			card.modulate = Color.WHITE if allowed else GameOverDialog.FADED_MODULATE

# --- Deck ---

func _build_deck_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "DeckPanel"
	panel.add_theme_stylebox_override(&"panel", UiTheme.window_style(float(MARGIN)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", MARGIN)
	panel.add_child(column)
	_count_label = Label.new()
	_count_label.name = "Count"
	_count_label.add_theme_font_size_override(&"font_size", UiTheme.font_size(UiTheme.FontSize.HEADING))
	column.add_child(_count_label)
	var rules := Label.new()
	rules.name = "Rules"
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = FREE_RULES_TEXT % StartingDeck.deck_size() if free_deck \
			else RULES_TEXT % (StartingDeck.TYPE_COUNTS.values() + [StartingDeck.MAX_COPIES])
	column.add_child(rules)
	deck_grid = CardGrid.new()
	deck_grid.name = "Cards"
	deck_grid.padding = DECK_PADDING
	deck_grid.custom_minimum_size.x = DECK_GRID_SIZE.x + DECK_PADDING * 2
	deck_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_grid.card_clicked.connect(func(card: Card) -> void: remove_card(card.data))
	deck_grid.card_viewed.connect(viewer.show_card)
	column.add_child(deck_grid)
	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", MARGIN)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	fill_button = _add_button(buttons, "FillButton", "Fill", fill)
	clear_button = _add_button(buttons, "ClearButton", "Clear", clear)
	start_button = _add_button(buttons, "StartButton", "Start", start)
	return panel

static func _add_button(parent: Container, button_name: String, text: String, on_pressed: Callable) -> Button:
	var button := ScreenBar.create_button(button_name, on_pressed)
	button.text = text
	parent.add_child(button)
	return button

## Takes one copy of `data` out of the deck, with the select sound.
func remove_card(data: CardData) -> void:
	Audio.play_sfx(Audio.Sfx.CARD_SELECT)
	deck.erase(data)
	_update_deck()

## Adds random cards up to a whole deck within the rules, keeping the
## player's (StartingDeck.fill_random()).
func fill() -> void:
	deck = StartingDeck.fill_random(deck, StartingDeck.load_available_pool(),
			0 if free_deck else StartingDeck.MAX_COPIES)
	_update_deck()

## Takes every card out of the deck.
func clear() -> void:
	deck.clear()
	_update_deck()

## Starts the run with the deck, if it is whole (StartingDeck.is_complete()).
func start() -> void:
	if StartingDeck.is_complete(deck, free_deck):
		RunManager.open_run(deck)

# Shows the deck, its count and what is missing, updates the tabs
# (_update_shelves()) and enables the buttons that would do something.
func _update_deck() -> void:
	_update_shelves()
	var cards : Array[Card] = []
	for data in Deck.sorted_for_view(deck):
		cards.append(Card.create(data))
	deck_grid.show_cards(cards, DECK_GRID_SIZE, DECK_MIN_SCALE, DECK_MAX_SCALE)
	var size := StartingDeck.deck_size()
	_count_label.text = COUNT_TEXT % [deck.size(), size]
	var missing := size - deck.size()
	if deck.is_empty():
		_status_label.text = EMPTY_TEXT
	elif missing == 1:
		_status_label.text = MISSING_ONE_TEXT
	else:
		_status_label.text = MISSING_TEXT % missing if missing > 0 else READY_TEXT
	fill_button.disabled = missing <= 0
	clear_button.disabled = deck.is_empty()
	start_button.disabled = not StartingDeck.is_complete(deck, free_deck)

## Every card shown in the deck, in order.
func get_deck_cards() -> Array[Card]:
	return deck_grid.get_cards()
