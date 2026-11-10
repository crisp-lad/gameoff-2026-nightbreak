class_name ShiftToken extends Node2D

## The shift token joins this group so abilities can look it up with
## get_shift_token().
const GROUP := &"shift_token"
## Most shifts that can be requested while one shift is being announced
## (e.g. by ShiftAbility). Cards whose abilities keep shifting back and forth
## would otherwise loop forever; the extra request is refused with an error.
const MAX_CHAINED_SHIFTS := 3

## The current shift. Change it with shift_to() or toggle() so the change is
## broadcast on EventBus.shifted.
var shift_type : Shift.Type = Shift.Type.DAY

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
var _chained := 0

# Joined in _init, not _ready, so a subclass overriding _ready can't skip it.
func _init() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	EventBus.game_started.connect(_on_game_started)

## Returns the shift token, or null if there is none.
static func get_shift_token() -> ShiftToken:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as ShiftToken

## Changes the shift and emits EventBus.shifted. A shift always goes from day
## to night or night to day: shifting to the current shift is an error and
## does nothing.
func shift_to(shift: Shift.Type) -> void:
	if shift == shift_type:
		push_error("ShiftToken: already in %s; a shift must change day to night or night to day." % Shift.Type.keys()[shift])
		return
	if _announcing:
		if _chained >= MAX_CHAINED_SHIFTS:
			push_error("ShiftToken: more than %d shifts chained off one shift; abilities are shifting back and forth in a loop." % MAX_CHAINED_SHIFTS)
			return
		_chained += 1
	shift_type = shift
	_announce(shift)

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
		EventBus.shifted.emit(_queue.pop_front())
	_announcing = false
	_chained = 0
