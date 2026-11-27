## Owns whose turn it is. Turns alternate between the player and the monster:
## ending one side's turn resolves its combat, then starts the other side's.
## The shift changes at the end of the monster's turn, before the player's
## turn starts, so each round is played in one shift.
##
## It also ends the game (end_game(), see GameResult): the player loses when
## their turn starts with both their hand and deck empty
## (Hand.is_out_of_cards()) and no creature of theirs in play, and wins when
## the monster card is killed (Combat discards it once every monster card is
## revealed). A monster card killed while a turn is ending ends the game
## only once the step that killed it (the combat or the poison)
## is over: the creatures that step depletes on the player's side are killed
## after the monster card, and the game's end must come after them, so
## EventBus.game_ended (and the combat log's last board) comes last.
## The player may end a turn without playing a card; a monster
## hitting them with no creature to block makes them discard instead
## (Combat). A player turn ended without playing a card brings fatigue
## (Combat.fatigue()): the monster's creatures get stronger at the end of the
## monster's combat that round, after its attacks and before the poison, so
## passing has a cost and creatures can't hold out forever once the cards run
## out. A player out of cards loses when their next turn starts with no
## creature left.
##
## The flow is one coroutine (end_turn()) rather than a state machine: the
## steps always run in the same order and nobody acts in between, so the
## order reads top to bottom. A flag tells a running turn from one that is
## ending.
##
## It counts the rounds (round_number): a round is a player turn and the
## monster turn after it, played in one shift. The shift token shows the
## count and the combat log names it. Find it with get_turn_manager().
class_name TurnManager extends Node

## The turn manager joins this group so get_turn_manager() can find it.
const GROUP := &"turn_manager"

## Resolves the attacks at the end of each turn. Set in the scene. Without
## one, turns end right away with no combat.
@export var combat : Combat

## The side whose turn it is. Only meaningful once start() was called. While
## a turn is ending it is still the ending side.
var current_side : Side.Type = Side.Type.PLAYER

## The current round, counted from 1 when the first player turn starts; 0
## before that. It goes up as each player turn starts, before turn_started is
## emitted, so its listeners read the new round.
var round_number := 0

# True while current_side's turn is running: from the turn starting until
# end_turn(). False before start() and while combat and the shift resolve.
var _running := false
# True once the game has ended; no turn starts after that.
var _game_over := false
# True once the player has played a card in the current player turn.
var _player_played := false
# True from a player turn ended without a card played until the fatigue it
# brings at the end of the monster's combat.
var _fatigue_pending := false
# True from end_turn() until the next turn starts: a monster kill then ends
# the game only after the current step (_on_killed(), _end_if_over()).
var _ending := false
# Whether a monster kill is waiting for the current step to end, and the
# result it ends the game with.
var _has_pending_result := false
var _pending_result := GameResult.Type.MONSTER_DEFEATED

# --- Lifecycle ---

# Joined in _init, not _ready, so a subclass overriding _ready can't skip it.
func _init() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	EventBus.killed.connect(_on_killed)
	EventBus.card_played.connect(_on_card_played)

# --- Lookup ---

## Returns the turn manager, or null if there is none.
static func get_turn_manager() -> TurnManager:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as TurnManager

# --- Turns ---

## Starts the first turn, `side`'s. Call it after EventBus.game_started has
## been emitted, so everything set up on game start (e.g. the deck shuffle)
## is done before the first turn draws cards.
func start(side: Side.Type) -> void:
	_begin_turn(side)

## True if `side` could end its turn now: it is its turn and the turn isn't
## already ending.
func can_end_turn(side: Side.Type) -> bool:
	return side == current_side and _running

## True if ending `side`'s turn now would bring fatigue (Combat.fatigue(), at
## the end of the monster's combat that round):
## it is the player's turn and they haven't played a card in it. Always
## false without a combat.
func will_fatigue(side: Side.Type) -> bool:
	return side == Side.Type.PLAYER and side == current_side and not _player_played and combat != null

## Ends `side`'s turn: emits turn_ended, so nothing more can be played, then
## resolves combat (await-ed, it is animated), then, after the monster's turn,
## ends the round: fatigue strikes if the player's turn brought it
## (will_fatigue()), poison hurts (Combat.poison_tick()) and the shift
## changes, and starts the other side's turn. A coroutine; await it
## to continue once the next turn has started. Ending a turn that can't end
## (the wrong side, or one that isn't running or is already ending) is an
## error and does nothing.
func end_turn(side: Side.Type) -> void:
	var side_name : String = Side.Type.keys()[side]
	if side != current_side:
		push_error("TurnManager: can't end %s's turn, it's %s's turn." % [side_name, Side.Type.keys()[current_side]])
		return
	if not _running:
		push_error("TurnManager: can't end %s's turn, it isn't running (not started, or already ending)." % side_name)
		return
	_running = false
	_ending = true
	EventBus.turn_ended.emit(side)
	if will_fatigue(side):
		_fatigue_pending = true
	if combat != null:
		await combat.resolve(side)
	if _end_if_over():
		return
	if side == Side.Type.MONSTER:
		if combat != null:
			if _fatigue_pending:
				_fatigue_pending = false
				combat.fatigue()
			await combat.poison_tick()
			if _end_if_over():
				return
		var token := ShiftToken.get_shift_token()
		if token != null:
			token.toggle()
			if _end_if_over():
				return
	_begin_turn(Side.opposite(side))

# Called after each step of a turn's end: ends the game for a monster kill
# that waited for the step (_on_killed()), and returns true if the game is
# over.
func _end_if_over() -> bool:
	if _has_pending_result:
		_has_pending_result = false
		end_game(_pending_result)
	return _game_over

func _begin_turn(side: Side.Type) -> void:
	_ending = false
	current_side = side
	_running = true
	if side == Side.Type.PLAYER:
		_player_played = false
		round_number += 1
	# The hand draws while turn_started is emitted, so it has drawn all it
	# can by the time the loss is checked.
	EventBus.turn_started.emit(current_side)
	if side == Side.Type.PLAYER:
		_check_out_of_cards()

func _on_card_played(side: Side.Type, _card: CardData) -> void:
	if side == Side.Type.PLAYER:
		_player_played = true

# --- Game end ---

## Ends the game for the reason `result`: no turn can end or start after
## this. Emits EventBus.game_ended. Does nothing if the game is already over.
func end_game(result: GameResult.Type) -> void:
	if _game_over:
		return
	_game_over = true
	_running = false
	EventBus.game_ended.emit(result)

# Ends the game if the player is out of cards with no creature in play to
# fight on.
func _check_out_of_cards() -> void:
	if _player_is_out_of_cards() and not _player_has_creatures():
		end_game(GameResult.Type.OUT_OF_CARDS)

# True if there is a player hand and it is out of cards. Without a hand
# (e.g. in tests of turn order) the player can't run out.
static func _player_is_out_of_cards() -> bool:
	var hand := Hand.get_player_hand()
	return hand != null and hand.is_out_of_cards()

# A creature can still fight on without cards, so it keeps the player in the
# game.
static func _player_has_creatures() -> bool:
	var play_area := PlayArea.get_for_side(Side.Type.PLAYER)
	return play_area != null and not play_area.get_creatures().is_empty()

# The monster card is only killed (rather than healed) once every monster
# card is revealed, so killing it wins the game, and the whole game if it is
# the run's boss. Without a run (tests of turn order) it is no boss. While a
# turn is ending, the win waits for the current step (see the class comment).
func _on_killed(side: Side.Type) -> void:
	if side != Side.Type.MONSTER:
		return
	var is_boss := RunManager.run != null and RunManager.run.is_boss_fight()
	var result := GameResult.Type.BOSS_DEFEATED if is_boss else GameResult.Type.MONSTER_DEFEATED
	if _ending and not _game_over:
		_has_pending_result = true
		_pending_result = result
	else:
		end_game(result)
