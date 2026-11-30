## Owns the current shift (shift_type) and announces every change on
## EventBus.shifted, logging it first (EventBus.logged) so the combat log has
## it before the lines of the abilities it triggers. Abilities find it with get_shift_token(). Its Icon sprite
## shows day_icon / night_icon, so build it from its scene in tests
## (GameTest.add_shift_token()).
##
## A number on the icon shows the current round (TurnManager.round_number),
## updated as each turn starts. It is hidden until the first round starts and
## when there is no TurnManager (tests).
##
## Clicking or tapping the icon emits `pressed` (a Control over the icon,
## ClickArea), e.g. to show the combat forecast (ForecastDisplay). The token
## itself does nothing with it. While `pulsing`, the icon swells and shrinks
## back, to show it can be tapped.
##
## Its Underlay holds the game area's grass background (ShiftBackground),
## whose GrassPush moves the blades around the cards and the cursor unless
## `grass_motion` is off or the game runs on a phone (MobileUi).
class_name ShiftToken extends Node2D

## Emitted when the icon is clicked or tapped.
signal pressed

## The shift token joins this group so abilities can look it up with
## get_shift_token().
const GROUP := &"shift_token"

## How much larger the icon gets at the top of a pulse, and how many
## seconds one pulse takes (`pulsing`).
const PULSE_SCALE := 0.08
const PULSE_PERIOD := 1.6

## Icons the token shows for each shift. Set in the scene.
@export var day_icon : Texture2D
@export var night_icon : Texture2D
## False to keep the background's grass still (GrassPush), e.g. in the card
## gallery, whose many cards would push it everywhere. Always off on a phone.
@export var grass_motion := true

## The current shift. Change it with shift_to() or toggle() so the change is
## broadcast on EventBus.shifted. The icon follows it.
var shift_type : Shift.Type = Shift.Type.DAY:
	set(value):
		shift_type = value
		if is_node_ready():
			_update_icon()

## True to pulse the icon (see the class comment); ForecastDisplay sets it
## while a tap would show the forecast. A purely visual effect: it doesn't
## pulse while animations are off (Animations).
var pulsing := false:
	set(value):
		pulsing = value
		if is_node_ready():
			_update_pulse()

@onready var _icon : Sprite2D = $Icon
# The icon's scale at rest, which a pulse swells from.
@onready var _icon_scale := _icon.scale
# Seconds into the current pulse.
var _pulse_time := 0.0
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
	_update_pulse()
	_add_click_area()
	_add_round_label()
	($Underlay/ShiftBackground/GrassPush as Node).set_process(grass_motion and not MobileUi.enabled)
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
	UiTheme.tint_icon(_icon, _icon.texture)

# Pulses only while `pulsing` and animations are on; at rest otherwise.
func _update_pulse() -> void:
	set_process(pulsing and Animations.enabled)
	_pulse_time = 0.0
	_icon.scale = _icon_scale

# Swells the icon by up to PULSE_SCALE and back, once every PULSE_PERIOD.
func _process(delta: float) -> void:
	_pulse_time = fmod(_pulse_time + delta, PULSE_PERIOD)
	var swell := 0.5 - 0.5 * cos(TAU * _pulse_time / PULSE_PERIOD)
	_icon.scale = _icon_scale * (1.0 + PULSE_SCALE * swell)

# --- Input ---

# A Control over the icon that takes its clicks, like a Card does
# (_gui_input), so a tap on a phone works too. Under the round label, which
# ignores the mouse.
func _add_click_area() -> void:
	var area := Control.new()
	area.name = "ClickArea"
	var icon_size := _icon.get_rect().size * _icon.scale
	area.size = icon_size
	area.position = _icon.position - icon_size / 2
	area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	area.gui_input.connect(_on_click_area_input)
	add_child(area)

func _on_click_area_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		Audio.play_sfx(Audio.Sfx.FORECAST_CLICK)
		pressed.emit()

# --- Round ---

# Centred on the icon, over it, with the digits' ink (not the font's line
# box) on the icon's centre, the way a stat's are on its badge
# (StatBadge.get_digit_rise()).
func _add_round_label() -> void:
	_round_label = OutlinedLabel.new(UiTheme.FontSize.NUMBER)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var icon_size := _icon.get_rect().size * _icon.scale
	_round_label.size = icon_size
	_round_label.visible = false
	add_child(_round_label)
	# Measured once in the tree, with the font it inherits.
	_round_label.position = _icon.position - icon_size / 2 \
			- Vector2(0.0, StatBadge.get_digit_rise(_round_label))

func _on_turn_started(_side: Side.Type) -> void:
	var turn_manager := TurnManager.get_turn_manager()
	_round_label.visible = turn_manager != null and turn_manager.round_number > 0
	if _round_label.visible:
		_round_label.text = str(turn_manager.round_number)
