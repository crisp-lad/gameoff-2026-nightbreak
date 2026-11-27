## Owns the current shift (shift_type) and announces every change on
## EventBus.shifted, logging it first (EventBus.logged) so the combat log has
## it before the lines of the abilities it triggers. Abilities find it with get_shift_token(). Its Icon sprite
## shows day_icon / night_icon, so build it from its scene in tests
## (GameTest.add_shift_token()).
##
## A number on the icon shows the current round (TurnManager.round_number),
## updated as each turn starts. It is hidden until the first round starts and
## when there is no TurnManager (tests).
class_name ShiftToken extends Node2D

## The shift token joins this group so abilities can look it up with
## get_shift_token().
const GROUP := &"shift_token"

## Font size of the round number on the icon, on desktop and on a phone.
const ROUND_FONT_SIZE := 48
const MOBILE_ROUND_FONT_SIZE := 64

## Icons the token shows for each shift. Set in the scene.
@export var day_icon : Texture2D
@export var night_icon : Texture2D

## The current shift. Change it with shift_to() or toggle() so the change is
## broadcast on EventBus.shifted. The icon follows it.
var shift_type : Shift.Type = Shift.Type.DAY:
	set(value):
		shift_type = value
		if is_node_ready():
			_update_icon()

@onready var _icon : Sprite2D = $Icon
var _round_label : OutlinedLabel

var is_day: bool :
	get():
		return shift_type == Shift.Type.DAY

var is_night: bool :
	get():
		return shift_type == Shift.Type.NIGHT

# Shifts waiting to be emitted. A shift requested while EventBus.shifted is
# being emitted (an ability reacting to it) waits until every listener got
# the current shift; emitting it right away would reach the remaining
# listeners before the shift they are still due to receive.
var _queue : Array[Shift.Type] = []
var _announcing := false
# Whether the shift change being announced takes no further shift: one was
# already chained off it, or it is final (see shift_to()).
var _chained := false

# --- Lifecycle ---

# Joined in _init, not _ready, so a subclass overriding _ready can't skip it.
func _init() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	_update_icon()
	_add_round_label()
	EventBus.game_started.connect(_on_game_started)
	EventBus.turn_started.connect(_on_turn_started)

# --- Lookup ---

## Returns the shift token, or null if there is none.
static func get_shift_token() -> ShiftToken:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as ShiftToken

# --- Shifting ---

## Changes the shift and emits EventBus.shifted. A shift always goes from day
## to night or night to day: shifting to the current shift is an error and
## does nothing.
##
## Only one shift can be chained off a shift change: while one is being
## announced, the first shift requested (e.g. by a ShiftAbility reacting to
## it) goes ahead, and any further request is a rule, not an error, and does
## nothing. Without it, two persistent cards that shift in opposite
## directions (Dread Wyrm on day, Sun Crest on night) would undo each other
## forever. The card reacting to the earlier shift wins.
##
## A `final` shift (every card's: ShiftAbility) can't have one chained off it
## at all, so a card played or revealed with a shift does what its text says:
## no card in play reacting to that shift can shift straight back. Only a
## shift that isn't a card's (the round's, TurnManager) can be shifted back
## by a card.
func shift_to(shift: Shift.Type, final := false) -> void:
	if shift == shift_type:
		push_error("ShiftToken: already in %s; a shift must change day to night or night to day." % Shift.Type.keys()[shift])
		return
	if not _takes_shifts():
		return
	# A chained shift is the last of its shift change; a final one allows
	# none after it.
	_chained = _announcing or final
	shift_type = shift
	_announce(shift)

## True if shift_to() would shift away from `shift` now: the game is in
## `shift`, and no shift is already chained off the one being announced, nor
## is it final. A ShiftAbility that can't shift does nothing (Ability.would_act()).
func can_shift_from(shift: Shift.Type) -> bool:
	return shift == shift_type and _takes_shifts()

# False while the shift change being announced already has its chained
# shift, or is final (shift_to()).
func _takes_shifts() -> bool:
	return not (_announcing and _chained)

func toggle() -> void:
	shift_to(Shift.opposite(shift_type))

# The starting shift is announced as is: it isn't a change of shift.
func _on_game_started() -> void:
	_announce(shift_type)

func _announce(shift: Shift.Type) -> void:
	_queue.append(shift)
	if _announcing:
		return
	_announcing = true
	while not _queue.is_empty():
		var next : Shift.Type = _queue.pop_front()
		# Logged here, not by a listener of `shifted`, so it always comes before
		# the lines of the abilities the shift triggers: listeners are called in
		# the order they connected, and PlayArea's static connection outlives
		# the scene reload between fights.
		EventBus.logged.emit("The shift is now %s" % Shift.Type.keys()[next])
		EventBus.shifted.emit(next)
	_announcing = false
	_chained = false

# --- Icon ---

func _update_icon() -> void:
	_icon.texture = day_icon if shift_type == Shift.Type.DAY else night_icon

# --- Round ---

# Centred on the icon, over it.
func _add_round_label() -> void:
	_round_label = OutlinedLabel.new(MOBILE_ROUND_FONT_SIZE if MobileUi.enabled else ROUND_FONT_SIZE)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var icon_size := _icon.get_rect().size * _icon.scale
	_round_label.size = icon_size
	_round_label.position = _icon.position - icon_size / 2
	_round_label.visible = false
	add_child(_round_label)

func _on_turn_started(_side: Side.Type) -> void:
	var turn_manager := TurnManager.get_turn_manager()
	_round_label.visible = turn_manager != null and turn_manager.round_number > 0
	if _round_label.visible:
		_round_label.text = str(turn_manager.round_number)
