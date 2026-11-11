class_name Card extends Panel

## Emitted when the mouse starts or stops pointing at the card.
signal hover_started
signal hover_ended
## Emitted when the left mouse button is pressed or released on the card.
## After a press the card keeps receiving mouse events until the button is
## released, even if the mouse has left it, so a release always follows.
signal pressed
signal released

## The card's definition. Base stats and abilities are read from here; this
## node only holds runtime state.
@export var data : CardData

var revealed := true

## Draws a border around the card, e.g. while a dragged card's ability would
## change it.
var highlighted := false:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()

## Stat label colors when modifiers raise or lower a stat from its base value.
const BUFFED_STAT_COLOR := Color.GREEN
const DEBUFFED_STAT_COLOR := Color.RED
## Border drawn while the card is highlighted.
const HIGHLIGHT_COLOR := Color.GOLD
const HIGHLIGHT_WIDTH := 4.0

# Text shown on the card: the day stat and ability on top, the night ones at
# the bottom.
@onready var _day_stat_label : Label = $DayStat
@onready var _day_ability_label : Label = $DayAbility
@onready var _night_stat_label : Label = $NightStat
@onready var _night_ability_label : Label = $NightAbility

# Modifiers that last until removed, by the shift whose stat they count
# towards. One that counts in both shifts is in both arrays.
var _day_permanent_modifiers : Array[StatModifier] = []
var _night_permanent_modifiers : Array[StatModifier] = []
# Modifiers that only count towards one shift's stat. They are removed when
# the card leaves that shift. Kept per shift (not one "current" array) because
# a neighbour may add a buff for the new shift before this card has switched
# to it; switching only clears the other shift's array, so that buff survives.
var _day_modifiers : Array[StatModifier] = []
var _night_modifiers : Array[StatModifier] = []

# The shift this card's abilities were last applied for.
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY

func _ready() -> void:
	_update_labels()
	mouse_entered.connect(hover_started.emit)
	mouse_exited.connect(hover_ended.emit)

# Runs after the Panel draws its background and before the child labels, so
# the border sits on the background without covering the text.
func _draw() -> void:
	if highlighted:
		# A stroke is centred on the rect's edge; inset it to stay inside.
		var inset := Vector2.ONE * HIGHLIGHT_WIDTH / 2.0
		draw_rect(Rect2(inset, size - inset * 2.0), HIGHLIGHT_COLOR, false, HIGHLIGHT_WIDTH)

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		pressed.emit()
	else:
		released.emit()
	accept_event()

# Only cards in play react to shifts; a card in a hand or a deck does not
# trigger its abilities. Reparenting a node exits and re-enters the tree, so
# moving a card into or out of a play area always passes through here.
func _enter_tree() -> void:
	if is_in_play():
		EventBus.shifted.connect(apply_shift)

# Runs while the card is still a child of its play area. Leaving play (e.g.
# returning to the hand) drops every modifier on the card, permanent ones
# included, and clears the active shift so it triggers again if played again.
func _exit_tree() -> void:
	if EventBus.shifted.is_connected(apply_shift):
		EventBus.shifted.disconnect(apply_shift)
		clear_modifiers()
		_has_active_shift = false

## True if the card is in play, that is, a child of a PlayArea.
func is_in_play() -> bool:
	return get_parent() is PlayArea

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	var total := get_base_stat(shift)
	for modifier in _permanent_modifiers(shift) + _shift_modifiers(shift):
		total += modifier.amount
	return total

## Adds a modifier that applies in both shifts until it is removed.
func add_modifier(modifier: StatModifier) -> void:
	for shift : Shift.Type in Shift.Type.values():
		add_stat_modifier(modifier, shift)

## Adds a modifier that only counts towards the given shift's stat, and,
## unlike add_shift_modifier(), lasts until it is removed.
func add_stat_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	_permanent_modifiers(shift).append(modifier)
	_update_labels()

## Adds a modifier that only counts towards the given shift's stat and is
## removed when this card leaves that shift.
func add_shift_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	_shift_modifiers(shift).append(modifier)
	_update_labels()

func remove_modifier(modifier: StatModifier) -> void:
	for modifiers in _all_modifier_arrays():
		modifiers.erase(modifier)
	_update_labels()

func clear_modifiers() -> void:
	for modifiers in _all_modifier_arrays():
		modifiers.clear()
	_update_labels()

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: removes the modifiers of every other
## shift, then triggers this shift's ability. Does nothing if the card is
## already in this shift, so modifiers never stack. A non-persistent card
## (INSTANCE) in play then resolves: it is discarded.
func apply_shift(shift: Shift.Type) -> void:
	if _has_active_shift and _active_shift == shift:
		return
	for other : Shift.Type in Shift.Type.values():
		if other != shift:
			_shift_modifiers(other).clear()
	_update_labels()
	_has_active_shift = true
	_active_shift = shift

	var ability := get_ability(shift)
	if ability != null:
		ability.trigger_ability(self, shift)
	if data != null and not data.is_persistent() and is_in_play():
		discard()

## Moves the card to its side's discard pile and frees this node. Used when an
## INSTANCE resolves and when a card is killed. The card is removed from its
## zone right away, not just queue_free(): other cards may trigger later in
## the same shift and must not see it as a neighbour. Leaving the tree first
## also lets abilities clean up (tree_exiting) before card_discarded is
## emitted. If the zone has no side or its side has no pile, the card is only
## freed.
func discard() -> void:
	var zone := get_parent() as SideNode
	if zone != null:
		zone.remove_child(self)
		var pile := DiscardPile.get_for_side(zone.side)
		if pile != null:
			pile.add_card(data)
	queue_free()

# Shows each shift's current stat (with modifiers) and ability text. The stat
# is hidden on cards without stats. Called whenever a modifier changes.
func _update_labels() -> void:
	_update_shift_labels(Shift.Type.DAY, _day_stat_label, _day_ability_label)
	_update_shift_labels(Shift.Type.NIGHT, _night_stat_label, _night_ability_label)

func _update_shift_labels(shift: Shift.Type, stat_label: Label, ability_label: Label) -> void:
	stat_label.visible = data != null and data.has_stats()
	var stat := get_stat(shift)
	var base_stat := get_base_stat(shift)
	stat_label.text = str(stat)
	if stat > base_stat:
		stat_label.add_theme_color_override("font_color", BUFFED_STAT_COLOR)
	elif stat < base_stat:
		stat_label.add_theme_color_override("font_color", DEBUFFED_STAT_COLOR)
	else:
		stat_label.remove_theme_color_override("font_color")
	var ability := get_ability(shift)
	ability_label.text = ability.get_description() if ability != null else ""

func _shift_modifiers(shift: Shift.Type) -> Array[StatModifier]:
	return _day_modifiers if shift == Shift.Type.DAY else _night_modifiers

func _permanent_modifiers(shift: Shift.Type) -> Array[StatModifier]:
	return _day_permanent_modifiers if shift == Shift.Type.DAY else _night_permanent_modifiers

func _all_modifier_arrays() -> Array[Array]:
	return [_day_permanent_modifiers, _night_permanent_modifiers, _day_modifiers, _night_modifiers]
