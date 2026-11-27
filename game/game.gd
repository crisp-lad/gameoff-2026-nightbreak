## The game scene, opened from the main menu (MainMenu). Each game is one
## fight of the current run
## (RunManager.get_run()): the player's deck gets the run's deck and the
## monster the run's monster, before the game starts.
extends Node2D

## Set in the scene.
@export var turn_manager : TurnManager
@export var deck : Deck
@export var monster : Monster

# Runs when the scene is created, before any of its UI is set up. It loads
# the player's options too (once; the main menu usually did already), so
# the pause menu's options start from them when the scene runs on its own.
func _init() -> void:
	MobileUi.apply_theme()
	Settings.load_saved()

# Runs after every child's _ready, so the deck and monster are set before
# game_started, and everything set up on game start (e.g. the deck shuffle,
# the monster's cards) is done before the first turn starts.
func _ready() -> void:
	var run := RunManager.get_run()
	# Before game_started, whose listeners shuffle the deck and the
	# monster's cards: a resumed fight deals as it did the first time.
	RunManager.seed_fight()
	# A copy: the Deck shuffles and draws from its own cards.
	deck.cards = run.deck.duplicate()
	monster.data = run.monster
	EventBus.game_started.emit()
	turn_manager.start(Side.Type.PLAYER)
