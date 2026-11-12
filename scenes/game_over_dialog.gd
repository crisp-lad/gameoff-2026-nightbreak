## Tells the player the game is over, whether they won and why, when
## EventBus.game_ended is emitted. Its button starts a new game.
class_name GameOverDialog extends AcceptDialog

const TITLES : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: "Victory",
	Side.Type.MONSTER: "Defeat",
}
const MESSAGES : Dictionary[GameResult.Type, String] = {
	GameResult.Type.MONSTER_DEFEATED: "Every monster card was revealed and the monster fell once more. You win!",
	GameResult.Type.NO_CARDS_IN_HAND: "You have no cards left to play. The monster wins.",
	GameResult.Type.NO_CREATURES: "You had no creatures to stop the monster's attack. The monster wins.",
}

func _ready() -> void:
	ok_button_text = "Play Again"
	# Only the button closes it: the game can't go on once it is over, so
	# closing it from its title bar opens it again.
	dialog_close_on_escape = false
	canceled.connect(popup_centered.call_deferred)
	EventBus.game_ended.connect(show_result)
	confirmed.connect(_restart)

## Shows the dialog for a game that ended with `result`.
func show_result(result: GameResult.Type) -> void:
	title = TITLES[GameResult.winner(result)]
	dialog_text = MESSAGES[result]
	popup_centered()

func _restart() -> void:
	get_tree().reload_current_scene()
