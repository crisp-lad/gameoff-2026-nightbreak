## Records what happens in the fight, one line each, so a player can copy or
## save it for a bug report (CombatLogDialog, opened by CombatLogButton). One
## per game scene: the scene is reloaded for every fight, so it holds this
## fight only. get_text() starts with a header (the game's version, the
## platform, the run's fight, the monster and the deck), then the lines:
## - from EventBus's own signals: each turn's start, each turn's end with a
##   snapshot of the board (describe()), draws, discards and the game's end,
##   with a last snapshot;
## - EventBus.logged lines, which the code that did something emits with the
##   details its other signals don't carry: plays (PlayArea), shifts
##   (ShiftToken), ability triggers (CardTrigger), hits, thorns, statuses,
##   poison, fatigue and reveals (Combat) and kills (Card). A line whose
##   order against other listeners' lines matters is logged this way, before
##   the signal is emitted: the order listeners are called in is the order
##   they connected, which a static or autoload connection (e.g.
##   PlayArea's on EventBus.shifted) keeps from one fight to the next;
## - every error and warning Godot logs, and printerr() messages, through a
##   Logger (_ErrorLogger), so a player's report shows the script errors they
##   never see.
## A face-down card is never named (name_of()): the log must not give away
## the monster's hidden cards.
##
## Each line starts with the seconds since the fight started. Only the last
## MAX_LINES lines are kept, the header always.
##
## With `echo` on, each line is also printed to the console, after
## ECHO_PREFIX, for the simulator, the game driver, tests or anything else
## that reads the output. It is on when the game is run from the editor (its
## debugger is attached, EngineDebugger.is_active()), so the lines show in
## the editor's Output panel, and when ECHO_ARG is on the command line (after
## `--`); tools may set it too. Headless runs from the command line (tests,
## the simulator) have no debugger, so their output stays short unless asked.
## Errors aren't echoed: Godot prints them already.
class_name CombatLog extends Node

## Emitted for each line added after the header, with its time stamp.
signal line_added(line: String)

## The combat log joins this group so it can be looked up with
## get_combat_log().
const GROUP := &"combat_log"
## The most lines kept after the header; the oldest go first.
const MAX_LINES := 5000
## The command line option (after `--`) that turns `echo` on.
const ECHO_ARG := "--combat-log"
## Starts every line echoed to the console, so its readers can pick them out.
const ECHO_PREFIX := "[combat] "
## How each kind of Godot error is labelled (Logger.ErrorType).
const ERROR_LABELS : Array[String] = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]
const HIDDEN_NAME := "a face-down card"
## A row's slot is its side's letter and its place from the left, from 1.
const SIDE_LETTERS : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: "P",
	Side.Type.MONSTER: "M",
}

## Prints each line to the console too (see the class comment).
static var echo := EngineDebugger.is_active() or OS.get_cmdline_user_args().has(ECHO_ARG)

var _header : PackedStringArray = []
var _lines : Array[String] = []
var _start_msec := Time.get_ticks_msec()
var _logger : _ErrorLogger

# --- Lifecycle ---

func _init() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	EventBus.game_started.connect(_on_game_started)
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.card_drawn.connect(_on_card_drawn)
	EventBus.card_discarded.connect(_on_card_discarded)
	EventBus.game_ended.connect(_on_game_ended)
	EventBus.logged.connect(add)

func _enter_tree() -> void:
	_logger = _ErrorLogger.new(_add_error)
	OS.add_logger(_logger)

func _exit_tree() -> void:
	OS.remove_logger(_logger)
	_logger = null

# --- Lookup ---

## Returns the combat log, or null if there is none.
static func get_combat_log() -> CombatLog:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as CombatLog

# --- Lines ---

## Adds `text` as a line, stamped with the seconds since the fight started,
## and echoes it (`echo`). A text of several lines is added as they are.
func add(text: String) -> void:
	_append(text)
	if echo:
		print(ECHO_PREFIX + _lines[-1])

## The lines added so far after the header, oldest first, with their time
## stamps.
func get_lines() -> Array[String]:
	return _lines.duplicate()

## The whole log as it is copied or saved: the header, then the lines.
func get_text() -> String:
	return "\n".join(_header) + "\n\n" + "\n".join(PackedStringArray(_lines))

func _append(text: String) -> void:
	var line := "[%.1fs] %s" % [(Time.get_ticks_msec() - _start_msec) / 1000.0, text]
	_lines.append(line)
	if _lines.size() > MAX_LINES:
		_lines.pop_front()
	line_added.emit(line)

# Called deferred by the logger, on the main thread, after Godot has printed
# the error itself, so it isn't echoed.
func _add_error(text: String) -> void:
	_append(text)

## Records Godot's errors and warnings, and printerr() messages, in the log.
## Godot may call a logger from any thread, so it hands each line to the log
## deferred, on the main thread.
class _ErrorLogger extends Logger:
	var _add : Callable

	func _init(add: Callable) -> void:
		_add = add

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		var text := "%s: %s (%s:%d, %s)" % [ERROR_LABELS[error_type] if error_type < ERROR_LABELS.size() else "ERROR",
				rationale if not rationale.is_empty() else code, file, line, function]
		for backtrace in script_backtraces:
			if not backtrace.is_empty():
				text += "\n" + backtrace.format(2, 4).trim_suffix("\n")
		_add.call_deferred(text)

	func _log_message(message: String, error: bool) -> void:
		if error:
			_add.call_deferred("ERROR: " + message.strip_edges())

# --- Header ---

func _on_game_started() -> void:
	_start_msec = Time.get_ticks_msec()
	_header = _build_header()
	if echo:
		for line in _header:
			print(ECHO_PREFIX + line)

static func _build_header() -> PackedStringArray:
	var header : PackedStringArray = ["Nightbreak combat log"]
	header.append("Version %s · Godot %s · %s%s" % [
			ProjectSettings.get_setting("application/config/version", "?"),
			Engine.get_version_info()["string"], OS.get_name(),
			" (phone layout)" if MobileUi.enabled else ""])
	header.append("Started %s" % Time.get_datetime_string_from_system(false, true))
	var run := RunManager.run
	if run == null:
		return header
	header.append("Fight %d of the run%s" % [run.get_fight_number(),
			", the boss" if run.is_boss_fight() else ""])
	if run.monster != null and run.monster.starting_card != null:
		header.append("Monster: %s (%s), %d cards" % [run.monster.starting_card.display_name,
				CardData.Rarity.keys()[run.monster.get_rarity()], run.monster.deck.size() + 1])
	var names : PackedStringArray = []
	for card in Deck.sorted_for_view(run.deck):
		names.append(card.display_name)
	header.append("Deck (%d): %s" % [names.size(), ", ".join(names)])
	return header

# --- Turns ---

func _on_turn_started(side: Side.Type) -> void:
	add("=== Round %d · %s · %s turn ===" % [_round_number(), _shift_name(), side_name(side)])

func _on_turn_ended(side: Side.Type) -> void:
	add("%s ends the turn. Board:\n%s" % [side_name(side), describe_board()])

func _on_game_ended(result: GameResult.Type) -> void:
	add("Game over: %s. Board:\n%s" % [GameResult.Type.keys()[result], describe_board()])

# The round TurnManager counts, or 0 without one (tests that emit turns
# themselves).
static func _round_number() -> int:
	var turn_manager := TurnManager.get_turn_manager()
	return 0 if turn_manager == null else turn_manager.round_number

static func _shift_name() -> String:
	var token := ShiftToken.get_shift_token()
	if token == null:
		return "?"
	var key : String = Shift.Type.keys()[token.shift_type]
	return key

# --- Piles ---

func _on_card_drawn(side: Side.Type, card: CardData) -> void:
	add("%s draws %s" % [side_name(side), card.display_name])

func _on_card_discarded(side: Side.Type, card: CardData) -> void:
	add("%s goes to the %s discard pile" % [card.display_name, side_name(side).to_lower()])

# --- Describing cards ---

## `side`'s name as the log writes it: "Player" or "Monster".
static func side_name(side: Side.Type) -> String:
	var key : String = Side.Type.keys()[side]
	return key.capitalize()

## How `card` is named in the log: its name and where it is, e.g.
## "Wolf [P2]" (the player's row, second from the left), "Brace [on P1]"
## (attached to the player's first creature) or "Wolf" (in the hand). A
## face-down card is "a face-down card [M3]", unless `reveal`, for a card
## about to be revealed.
static func name_of(card: Card, reveal := false) -> String:
	var shown := HIDDEN_NAME if not card.revealed and not reveal else card.data.display_name
	var host := card.get_host()
	if host != null:
		return "%s [on %s]" % [shown, _slot_of(host)]
	if card.get_parent() is PlayArea:
		return "%s [%s]" % [shown, _slot_of(card)]
	return shown

# The slot of `card` in its play area's row, e.g. "P2".
static func _slot_of(card: Card) -> String:
	var area := card.get_parent() as PlayArea
	if area == null:
		return "?"
	return "%s%d" % [SIDE_LETTERS[area.side], area.get_cards().find(card) + 1]

## One line for `card` in `shift`: its name, type and rarity, its stats and
## statuses (statuses_of()) and its ability's text, e.g.
## "Wolf CREATURE/COMMON dmg 3 armor 1 life 4/6 poison 1 | +1 damage". A
## face-down card is only "(face down)". The game driver prints it too.
static func describe(card: Card, shift: Shift.Type) -> String:
	if not card.revealed:
		return "(face down)"
	var text := "%s %s/%s" % [card.data.display_name, CardData.Type.keys()[card.data.type],
			CardData.Rarity.keys()[card.data.rarity]]
	if card.data.has_stats():
		text += " dmg %d armor %d life %d/%d" % [card.get_damage(shift), card.get_armor(shift),
				card.get_life(), card.get_max_life()]
		var statuses := statuses_of(card, shift)
		if not statuses.is_empty():
			text += " " + statuses
	if card.is_used_up():
		text += " (used up)"
	if card.held_back:
		text += " (held back)"
	var ability := card.get_ability(shift)
	if ability != null:
		text += " | " + AbilityText.to_plain(ability.get_description(card.data, shift))
	return text

## `card`'s thorns, statuses, on-hit statuses (Card.get_on_hit_amount()) and
## pierce in `shift`, those it has, in the card face's order, e.g.
## "thorns 2 poison 1 on-hit brittle 1 pierce 2"; empty if it has none.
static func statuses_of(card: Card, shift: Shift.Type) -> String:
	var parts : PackedStringArray = []
	var counts : Dictionary[String, int] = {
		"thorns": card.get_thorns(shift),
		"poison": card.get_poison(shift),
		"brittle": card.get_brittle(shift),
		"frail": card.get_frail(shift),
	}
	for status : OnHit.Status in OnHit.STATUS_NAMES:
		counts["on-hit " + OnHit.STATUS_NAMES[status].to_lower()] = card.get_on_hit_amount(status, shift)
	counts["pierce"] = card.get_pierce(shift)
	for status in counts:
		if counts[status] > 0:
			parts.append("%s %d" % [status, counts[status]])
	return " ".join(parts)

## Every card in play and in the player's hand, one per line, indented
## (describe()): each row left to right, with the cards attached to each
## creature under it, then the hand and the piles' counts.
static func describe_board() -> String:
	var token := ShiftToken.get_shift_token()
	var shift := token.shift_type if token != null else Shift.Type.DAY
	var lines : PackedStringArray = []
	for side : Side.Type in [Side.Type.PLAYER, Side.Type.MONSTER]:
		var area := PlayArea.get_for_side(side)
		if area == null:
			continue
		lines.append("  %s row:%s" % [side_name(side), " (empty)" if area.get_cards().is_empty() else ""])
		for card in area.get_cards():
			lines.append("    %s %s" % [_slot_of(card), describe(card, shift)])
			for attached in card.get_attached_cards():
				lines.append("      + %s" % describe(attached, shift))
	var hand := Hand.get_player_hand()
	if hand != null:
		var names : PackedStringArray = []
		for card in hand.get_cards():
			names.append(card.data.display_name)
		lines.append("  Hand (%d/%d): %s" % [names.size(), hand.get_hand_size(), ", ".join(names)])
	var deck := Deck.get_for_side(Side.Type.PLAYER)
	var pile := DiscardPile.get_for_side(Side.Type.PLAYER)
	if deck != null and pile != null:
		lines.append("  Draw pile %d · discard pile %d" % [deck.cards.size(), pile.cards.size()])
	return "\n".join(lines)
