## Tells the player the game is over, whether they won and why, and how many
## monsters they have defeated this run, when EventBus.game_ended is emitted.
## The button moves the run on (RunManager.continue_run()): after a win, on
## to the next monster; after a loss, to a new run.
##
## After a win it also shows two tabs:
## - Reward: the reward cards (Run.pick_rewards()). The player clicks one to
##   pick it, which makes it glow; clicking it again picks none, which skips
##   the reward. While the deck has no room for another card
##   (Run.has_room()), no reward can be picked: the reward cards are faded and
##   the note says to remove a card first.
## - Deck: the run's deck, sorted like the draw pile (Deck.sorted_for_view()).
##   The player may click one card to remove it from the deck, which fades it;
##   clicking it again, or another card, changes their mind. The card is only
##   removed when the run moves on.
##
## After a win the Status label above the button says what pressing it will
## do (get_status_text()): take the picked reward or skip it, and remove the
## chosen card.
##
## Its content (the Message label, the Tabs and the Status label) is built in
## code: an AcceptDialog lays every child over its own dialog_text label, so
## the text is in Message instead.
class_name GameOverDialog extends AcceptDialog

const TITLES : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: "Victory",
	Side.Type.MONSTER: "Defeat",
}
const BUTTON_TEXTS : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: "Next Monster",
	Side.Type.MONSTER: "New Run",
}
const MESSAGES : Dictionary[GameResult.Type, String] = {
	GameResult.Type.MONSTER_DEFEATED: "Every monster card was revealed. You win!",
	GameResult.Type.OUT_OF_CARDS: "Your hand and deck are both empty and no creature of yours is left in play. The monster wins.",
}
## Follows the result's message: on the same line after a win, on its own
## line after a loss, whose message is too long for both to fit across a
## phone's viewport.
const DEFEATED_TEXT := "Monsters defeated this run: %d."
const DEFEATED_SEPARATORS : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: " ",
	Side.Type.MONSTER: "\n\n",
}
const DECK_TAB := "Deck (%d)"
const REWARD_TEXT := "Choose a card to add to your deck. Click it again to skip the reward."
const DECK_FULL_TEXT := "Your deck is full (%d cards), so these cards can't be picked. Remove a card in the Deck tab first."
## The Status label after a win: the choices the button applies, joined by
## " and ", as a sentence.
const TAKE_FORMAT := "take %s"
const SKIP_REWARD_TEXT := "skip the reward"
const SKIP_FULL_TEXT := "skip the reward (your deck is full)"
const REMOVE_FORMAT := "remove %s"
const REMOVE_TEXT := "You may choose a card to remove from your deck:"
const REMOVING_TEXT := "%s will be removed from your deck. Click it again to keep it."
## How a deck card chosen for removal, and a reward that can't be picked,
## are shown.
const FADED_MODULATE := Color(1.0, 1.0, 1.0, 0.35)
## Space between the reward cards and around the row, wide enough for a
## picked card's glow (CardHighlight.GLOW_WIDTH, scaled by the reward scale).
const REWARD_SPACING := 32
## How large the reward cards are shown, so they can be read: larger on a
## phone (MobileUi).
const REWARD_SCALE := 1.5
const MOBILE_REWARD_SCALE := 2.0
## The room the deck's cards take (CardGrid), DECK_PADDING around them: off
## a phone 6 columns and 2 rows at DECK_CARD_SCALE, the rest scroll. On a
## phone they are scaled between the two scales, and the dialog, padding
## included, still fits in the viewport.
const DECK_GRID_SIZE := Vector2(1040.0, 464.0)
const DECK_CARD_SCALE := 1.0
const DECK_PADDING := 16
const MOBILE_DECK_GRID_SIZE := Vector2(1728.0, 416.0)
const MOBILE_DECK_MIN_SCALE := 1.25
const MOBILE_DECK_MAX_SCALE := 2.0

var _message : Label
var _tabs : TabContainer
var _reward_note : Label
var _rewards : HBoxContainer
var _deck_note : Label
var _deck : CardGrid
var _status : Label
# Whether the player won the game shown.
var _won := false
# The reward card the player picked, null until they pick one.
var _picked : CardData
# The shown deck card the player chose to remove, null if none.
var _removed : Card

# --- Lifecycle ---

func _ready() -> void:
	# Only the button closes it: the game can't go on once it is over. An
	# empty close icon hides the title bar's close button, and with it the
	# spot that takes the click.
	dialog_close_on_escape = false
	add_theme_icon_override(&"close", ImageTexture.new())
	EventBus.game_ended.connect(show_result)
	confirmed.connect(func() -> void: RunManager.continue_run(_won, _picked, _get_removed_data()))
	_build_content()

func _build_content() -> void:
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", REWARD_SPACING)
	add_child(content)
	_message = _add_label(content, "Message")
	_tabs = TabContainer.new()
	_tabs.name = "Tabs"
	# The same size on either tab, so switching tabs doesn't resize the dialog.
	_tabs.use_hidden_tabs_for_min_size = true
	content.add_child(_tabs)
	var reward_tab := _add_tab("Reward")
	_reward_note = _add_label(reward_tab, "Note", true)
	_rewards = HBoxContainer.new()
	_rewards.name = "Rewards"
	_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards.add_theme_constant_override(&"separation", REWARD_SPACING)
	reward_tab.add_child(_rewards)
	var deck_tab := _add_tab("Deck")
	_deck_note = _add_label(deck_tab, "Note", true)
	_deck = CardGrid.new()
	_deck.name = "Cards"
	_deck.padding = DECK_PADDING
	_deck.card_clicked.connect(_choose_removal)
	deck_tab.add_child(_deck)
	_status = _add_label(content, "Status", true)

# Adds a tab named `tab_name` to the Tabs and returns it.
func _add_tab(tab_name: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = tab_name
	tab.add_theme_constant_override(&"separation", CardGrid.CARD_SPACING)
	_tabs.add_child(tab)
	return tab

# Adds a label named `label_name` to `parent`, its text centered if
# `centered`, and returns it.
func _add_label(parent: Node, label_name: String, centered := false) -> Label:
	var label := Label.new()
	label.name = label_name
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

# --- Result ---

## Shows the dialog for a game that ended with `result`.
func show_result(result: GameResult.Type) -> void:
	var winner := GameResult.winner(result)
	_won = winner == Side.Type.PLAYER
	title = TITLES[winner]
	ok_button_text = BUTTON_TEXTS[winner]
	# The run only records this game's win once the button is pressed.
	var defeated := RunManager.get_run().defeated.size() + (1 if _won else 0)
	_message.text = MESSAGES[result] + DEFEATED_SEPARATORS[winner] + DEFEATED_TEXT % defeated
	_tabs.visible = _won
	_status.visible = _won
	if _won:
		_show_rewards(RunManager.get_run().pick_rewards())
		_show_deck(RunManager.get_run().deck)
		_tabs.current_tab = 0
		_update_choices()
	popup_centered()

# Shows the notes, the faded rewards and the status for what the player has
# chosen.
func _update_choices() -> void:
	var has_room := RunManager.get_run().has_room(_get_removed_data())
	_reward_note.text = REWARD_TEXT if has_room else DECK_FULL_TEXT % Run.MAX_DECK_SIZE
	for card in get_reward_cards():
		card.modulate = Color.WHITE if has_room else FADED_MODULATE
	_deck_note.text = REMOVE_TEXT if _removed == null else REMOVING_TEXT % _removed.data.display_name
	_status.text = get_status_text()

## After a win, what the button will do: take the picked reward or skip it,
## and remove the chosen card, e.g.
## "Take Grove Warden and remove Dawn Sentry."
func get_status_text() -> String:
	var parts : Array[String] = []
	if _picked != null:
		parts.append(TAKE_FORMAT % _picked.display_name)
	else:
		var has_room := RunManager.get_run().has_room(_get_removed_data())
		parts.append(SKIP_REWARD_TEXT if has_room else SKIP_FULL_TEXT)
	if _removed != null:
		parts.append(REMOVE_FORMAT % _removed.data.display_name)
	var text := " and ".join(parts)
	return text.left(1).to_upper() + text.substr(1) + "."

# --- Rewards ---

## The reward cards shown, left to right.
func get_reward_cards() -> Array[Card]:
	return CardFrame.get_cards(_rewards)

# Shows a card for each of `rewards` to pick from, none picked.
func _show_rewards(rewards: Array[CardData]) -> void:
	_picked = null
	var card_scale := MOBILE_REWARD_SCALE if MobileUi.enabled else REWARD_SCALE
	for data in rewards:
		var card := Card.create_for_display(data)
		card.pressed.connect(_pick.bind(card))
		_rewards.add_child(CardFrame.create(card, card_scale))

# Picks `card`'s reward and makes it glow instead of the one picked before,
# unless the deck has no room for it. Picks none if it was picked already.
func _pick(card: Card) -> void:
	if card.data == _picked:
		_set_picked(null)
	elif RunManager.get_run().has_room(_get_removed_data()):
		_set_picked(card)

# Makes `card` (null for none) the picked reward, the only one that glows.
func _set_picked(card: Card) -> void:
	_picked = card.data if card != null else null
	for shown in get_reward_cards():
		shown.highlight_now = shown == card
	_update_choices()

# --- Deck ---

## The run's deck cards shown in the Deck tab.
func get_deck_cards() -> Array[Card]:
	return _deck.get_cards()

# Shows a card for each of `deck`'s, none chosen for removal.
func _show_deck(deck: Array[CardData]) -> void:
	_removed = null
	_tabs.set_tab_title(1, DECK_TAB % deck.size())
	var cards : Array[Card] = []
	for data in Deck.sorted_for_view(deck):
		cards.append(Card.create_for_display(data))
	if MobileUi.enabled:
		_deck.show_cards(cards, MOBILE_DECK_GRID_SIZE, MOBILE_DECK_MIN_SCALE, MOBILE_DECK_MAX_SCALE)
	else:
		_deck.show_cards(cards, DECK_GRID_SIZE, DECK_CARD_SCALE, DECK_CARD_SCALE)

# Chooses `card` for removal and fades it, or keeps it if it was chosen
# already. A picked reward is dropped when that leaves no room for it.
func _choose_removal(card: Card) -> void:
	_removed = null if card == _removed else card
	for shown in get_deck_cards():
		shown.modulate = FADED_MODULATE if shown == _removed else Color.WHITE
	if _picked != null and not RunManager.get_run().has_room(_get_removed_data()):
		_set_picked(null)
	_update_choices()

# The data of the card chosen for removal, null if none.
func _get_removed_data() -> CardData:
	return _removed.data if _removed != null else null
