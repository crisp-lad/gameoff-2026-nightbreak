## Tells the player the game is over, whether they won and why, and how many
## monsters they have defeated this run, when EventBus.game_ended is emitted.
## After a win it also shows the reward cards (Run.pick_rewards()): the
## player clicks one to pick it, which makes it glow, and can only press the
## button once one is picked. The button moves the run on
## (RunManager.continue_run()): after a win, on to the next monster with the
## picked card added to the deck; after a loss, to a new run.
##
## Its content (the Message label and the Rewards row of cards) is built in
## code: an AcceptDialog lays every child over its own dialog_text label,
## so the text is in Message instead.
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
	GameResult.Type.MONSTER_DEFEATED: "Every monster card was revealed and the monster fell once more. You win!",
	GameResult.Type.NO_CARDS_IN_HAND: "You have no cards left to play. The monster wins.",
	GameResult.Type.NO_CREATURES: "You had no creatures to stop the monster's attack. The monster wins.",
}
const DEFEATED_TEXT := "\n\nMonsters defeated this run: %d"
const REWARD_TEXT := "\n\nChoose a card to add to your deck:"
## Space between the reward cards and around the row, wide enough for a
## picked card's glow (Card.GLOW_WIDTH, scaled by the reward scale).
const REWARD_SPACING := 32
## How large the reward cards are shown, so they can be read: larger on a
## phone (MobileUi).
const REWARD_SCALE := 1.5
const MOBILE_REWARD_SCALE := 2.0

var _message : Label
var _rewards : HBoxContainer
# Whether the player won the game shown.
var _won := false
# The reward card the player picked, null until they pick one.
var _picked : CardData

# --- Lifecycle ---

func _ready() -> void:
	# Only the button closes it: the game can't go on once it is over. An
	# empty close icon hides the title bar's close button, and with it the
	# spot that takes the click.
	dialog_close_on_escape = false
	add_theme_icon_override(&"close", ImageTexture.new())
	EventBus.game_ended.connect(show_result)
	confirmed.connect(func() -> void: RunManager.continue_run(_won, _picked))
	_build_content()

func _build_content() -> void:
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", REWARD_SPACING)
	add_child(content)
	_message = Label.new()
	_message.name = "Message"
	content.add_child(_message)
	_rewards = HBoxContainer.new()
	_rewards.name = "Rewards"
	_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards.add_theme_constant_override(&"separation", REWARD_SPACING)
	content.add_child(_rewards)

# --- Result ---

## Shows the dialog for a game that ended with `result`.
func show_result(result: GameResult.Type) -> void:
	var winner := GameResult.winner(result)
	_won = winner == Side.Type.PLAYER
	title = TITLES[winner]
	ok_button_text = BUTTON_TEXTS[winner]
	# The run only records this game's win once the button is pressed.
	var defeated := RunManager.get_run().defeated.size() + (1 if _won else 0)
	_message.text = MESSAGES[result] + DEFEATED_TEXT % defeated
	if _won:
		_show_rewards(RunManager.get_run().pick_rewards())
	popup_centered()

# --- Rewards ---

## The reward cards shown, left to right.
func get_reward_cards() -> Array[Card]:
	return CardFrame.get_cards(_rewards)

# Shows a card for each of `rewards` to pick from. The button stays disabled
# until one is picked, unless there is none to pick.
func _show_rewards(rewards: Array[CardData]) -> void:
	_picked = null
	var card_scale := MOBILE_REWARD_SCALE if MobileUi.enabled else REWARD_SCALE
	for data in rewards:
		var card := Card.create(data)
		card.pressed.connect(_pick.bind(card))
		_rewards.add_child(CardFrame.create(card, card_scale))
	if not rewards.is_empty():
		_message.text += REWARD_TEXT
		get_ok_button().disabled = true

# Picks `card`'s reward and makes it glow instead of the one picked before.
func _pick(card: Card) -> void:
	_picked = card.data
	for shown in get_reward_cards():
		shown.highlight_now = shown == card
	get_ok_button().disabled = false
