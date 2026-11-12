## Owns whose turn it is. Turns alternate between the player and the monster:
## ending one side's turn resolves its combat, then starts the other side's.
## The shift changes at the end of the monster's turn, before the player's
## turn starts, so each round is played in one shift.
##
## It also ends the game (end_game(), see GameResult): the player loses at
## the start of a turn with no card in hand to play, or when the monster
## attacks and they have no creature to block it (it hits them directly), and
## wins when the monster card is killed (Combat discards it once every monster
## card is revealed).
##
## The flow is one coroutine (end_turn()) rather than a state machine: the
## steps always run in the same order and nobody acts in between, so the
## order reads top to bottom. A flag tells a running turn from one that is
## ending.
class_name TurnManager extends Node

## Resolves the attacks at the end of each turn. Set in the scene. Without
## one, turns end right away with no combat.
@export var combat : Combat

## The side whose turn it is. Only meaningful once start() was called. While
## a turn is ending it is still the ending side.
var current_side : Side.Type = Side.Type.PLAYER

# True while current_side's turn is running: from the turn starting until
# end_turn(). False before start() and while combat and the shift resolve.
var _running := false
# Cards current_side has played this turn.
var _cards_played := 0
# True once the game has ended; no turn starts after that.
var _game_over := false

# --- Lifecycle ---

func _ready() -> void:
	EventBus.card_played.connect(_on_card_played)
	EventBus.killed.connect(_on_killed)

# --- Turns ---

## Starts the first turn, `side`'s. Call it after EventBus.game_started has
## been emitted, so everything set up on game start (e.g. the deck shuffle)
## is done before the first turn draws cards.
func start(side: Side.Type) -> void:
	_begin_turn(side)

## True if `side` could end its turn now: it is its turn, the turn isn't
## already ending, and it doesn't still have to play a card
## (must_play_card()).
func can_end_turn(side: Side.Type) -> bool:
	return side == current_side and _running and not must_play_card(side)

## True while `side` can't end its turn because it hasn't played a card yet:
## the player must play at least one card each turn. Not required when no card
## in the player's hand can be played (Hand.has_playable_card()), e.g. the hand
## is empty (a player turn that starts with an empty hand loses the game right
## away) or only holds MODIFIER cards while no creature is in play. Always
## false for the monster and outside `side`'s turn.
func must_play_card(side: Side.Type) -> bool:
	if side != Side.Type.PLAYER or side != current_side or not _running or _cards_played > 0:
		return false
	var hand := Hand.get_player_hand()
	return hand != null and hand.has_playable_card()

## Ends `side`'s turn: emits turn_ended, so nothing more can be played, then
## resolves combat (await-ed, it is animated), then, after the monster's turn,
## changes the shift, and starts the other side's turn. A coroutine; await it
## to continue once the next turn has started. Ending a turn that can't end
## (the wrong side, one that isn't running or is already ending, or the
## player's before they played a card) is an error and does nothing.
func end_turn(side: Side.Type) -> void:
	var side_name : String = Side.Type.keys()[side]
	if side != current_side:
		push_error("TurnManager: can't end %s's turn, it's %s's turn." % [side_name, Side.Type.keys()[current_side]])
		return
	if not _running:
		push_error("TurnManager: can't end %s's turn, it isn't running (not started, or already ending)." % side_name)
		return
	if must_play_card(side):
		push_error("TurnManager: can't end %s's turn, it must play a card first." % side_name)
		return
	_running = false
	EventBus.turn_ended.emit(side)
	if combat != null:
		var hit_directly : bool = await combat.resolve(side)
		if hit_directly and side == Side.Type.MONSTER:
			end_game(GameResult.Type.NO_CREATURES)
	if _game_over:
		return
	if side == Side.Type.MONSTER:
		var token := ShiftToken.get_shift_token()
		if token != null:
			token.toggle()
	_begin_turn(Side.opposite(side))

func _begin_turn(side: Side.Type) -> void:
	current_side = side
	_cards_played = 0
	_running = true
	# The hand draws while turn_started is emitted, so it is full by the
	# time the loss is checked.
	EventBus.turn_started.emit(current_side)
	if side == Side.Type.PLAYER and _player_hand_is_empty():
		end_game(GameResult.Type.NO_CARDS_IN_HAND)

# Cards played outside a running turn (e.g. the monster's cards on game start)
# don't count.
func _on_card_played(side: Side.Type, _card: CardData) -> void:
	if _running and side == current_side:
		_cards_played += 1

# --- Game end ---

## Ends the game for the reason `result`: no turn can end or start after
## this. Emits EventBus.game_ended. Does nothing if the game is already over.
func end_game(result: GameResult.Type) -> void:
	if _game_over:
		return
	_game_over = true
	_running = false
	EventBus.game_ended.emit(result)

# True if there is a player hand and it holds no card. Without a hand (e.g.
# in tests of turn order) there is no rule about playing cards.
static func _player_hand_is_empty() -> bool:
	var hand := Hand.get_player_hand()
	return hand != null and hand.get_cards().is_empty()

# The monster card is only killed (rather than healed) once every monster
# card is revealed, so killing it wins the game.
func _on_killed(side: Side.Type) -> void:
	if side == Side.Type.MONSTER:
		end_game(GameResult.Type.MONSTER_DEFEATED)
