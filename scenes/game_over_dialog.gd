## Tells the player the game is over, whether they won and why, and how many
## monsters they have defeated this run, when EventBus.game_ended is emitted.
## Its button moves the run on (RunManager.continue_run()): after a win, on
## to the next monster with the same deck; after a loss, to a new run.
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

# Whether the player won the game shown.
var _won := false

func _ready() -> void:
	# Only the button closes it: the game can't go on once it is over, so
	# closing it from its title bar opens it again.
	dialog_close_on_escape = false
	canceled.connect(popup_centered.call_deferred)
	EventBus.game_ended.connect(show_result)
	confirmed.connect(func() -> void: RunManager.continue_run(_won))

## Shows the dialog for a game that ended with `result`.
func show_result(result: GameResult.Type) -> void:
	var winner := GameResult.winner(result)
	_won = winner == Side.Type.PLAYER
	title = TITLES[winner]
	ok_button_text = BUTTON_TEXTS[winner]
	# The run only records this game's win once the button is pressed.
	var defeated := RunManager.get_run().defeated.size() + (1 if _won else 0)
	dialog_text = MESSAGES[result] + DEFEATED_TEXT % defeated
	popup_centered()
