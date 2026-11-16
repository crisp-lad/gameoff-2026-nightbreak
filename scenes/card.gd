## The one generic card scene. Its definition is `data` (a shared CardData);
## the node holds only per-card runtime state: stat modifiers, protections,
## damage taken, the active shift and whether it is face up. It stays generic: it exposes
## modifier primitives and signals and never knows about concrete abilities.
## In play it is a child of a PlayArea, or of a creature it is attached to
## (get_host(), get_attached_cards()); only cards in play react to shifts
## (apply_shift(), driven by PlayArea). Leaving play clears its modifiers,
## protections, damage and active shift. A card that leaves play for good goes through
## discard(). Its tilt, height off the table and flight into play are drawn
## by its CardMotion child.
class_name Card extends Panel

## Emitted when the mouse starts or stops pointing at the card.
signal hover_started
signal hover_ended
## Emitted when the left mouse button is pressed or released on the card.
## After a press the card keeps receiving mouse events until the button is
## released, even if the mouse has left it, so a release always follows.
signal pressed
signal released
## Emitted when a face-down card is revealed, after its ability has triggered
## (see revealed).
signal turned_face_up
## Emitted when a card played (land_from()) has flown to its place and landed.
signal landed

## The card's definition. Base stats and abilities are read from here; this
## node only holds runtime state.
@export var data : CardData

## False while the card is face down: only its back is shown, so its type,
## stats and abilities stay hidden, and its abilities don't trigger. Revealing
## a card in play applies the current shift, so its ability triggers then.
## Set it before the card enters play to deal it face down. Hiding a card
## that is already in play doesn't undo effects it has already given.
var revealed := true:
	set(value):
		if revealed == value:
			return
		revealed = value
		if is_node_ready():
			_update_face()
		if revealed and is_in_play():
			apply_current_shift()
		# Its abilities now count for its creature's shield
		# (shows_protection()).
		var host := get_host()
		if host != null:
			host._update_labels()
		if revealed:
			turned_face_up.emit()

## Shown instead of the card type's icon (TYPE_ICONS) when set, e.g. on the
## monster's starting card (Monster). Hidden while the card is face down.
var icon_override : Texture2D:
	set(value):
		icon_override = value
		if is_node_ready():
			_update_face()

## Shown in the middle of the card while it is face down, e.g. the monster's
## card back (Monster). No icon if null.
var back_icon : Texture2D:
	set(value):
		back_icon = value
		if is_node_ready():
			_update_face()

## The shifts in which a dragged card's ability would change this card, in
## Shift.Type order. A border in each shift's color is drawn for each one,
## nested if there are both (Shift.COLORS). Empty for no border.
var highlight_shifts : Array[Shift.Type] = []:
	set(value):
		if highlight_shifts != value:
			highlight_shifts = value
			queue_redraw()

## True if the dragged card's ability for the current shift would change this
## card, so the change happens as soon as it is dropped. Drawn as a pulsing
## glow around the card.
var highlight_now := false:
	set(value):
		if highlight_now != value:
			highlight_now = value
			# Processing only redraws the pulse.
			set_process(value)
			queue_redraw()

## False for a card that is only shown, not about to be played
## (create_for_display()): unless it has an active shift, the shift token's
## shift dims nothing on it (abilities, shields) and its stats show no damage
## or life icon, so e.g. a discarded card doesn't look as if the current shift
## applies to it. Set it before the card is ready.
var shows_current_shift := true

## Damage taken since the card was last healed. It counts against the life
## stat (get_life()), whichever shift's stat that is, so it is a plain count
## rather than a StatModifier: a modifier sits on one shift's stat, and life
## moves to the other stat when the shift changes. Every card in play is
## healed when a turn starts (PlayArea), and leaving play heals too.
var damage_taken := 0:
	set(value):
		damage_taken = value
		if is_node_ready():
			_update_labels()

## Stat label colors when modifiers raise or lower a stat from its base value.
const BUFFED_STAT_COLOR := Color.GREEN
const DEBUFFED_STAT_COLOR := Color.RED
## Color of the life stat label while the card is damaged. It then shows the
## remaining life over the life stat.
const DAMAGED_STAT_COLOR := Color.ORANGE
## Opacity of the ability label and shield icon for the shift that won't
## trigger (see _is_inactive_shift()), so the player sees which ability and
## protection apply now.
const INACTIVE_SHIFT_ALPHA := 0.35
## Icons next to the stats: the stat of the shift that triggers deals damage,
## the other one is the card's life (get_damage(), get_life()).
const DAMAGE_ICON : Texture2D = preload("res://assets/damage.svg")
const LIFE_ICON : Texture2D = preload("res://assets/life.svg")
## Space between a stat's icon and its number. Without the icon, the number
## moves left into the icon's place.
const STAT_ICON_GAP := 4.0
const HIGHLIGHT_WIDTH := 4.0
## Draw order of a card moving across the board (dragged, attacking, flying to
## or from a pile): above the cards around it and the play areas, which come
## later in the scene tree.
const MOVING_Z_INDEX := 10
## Glow drawn outside the card while highlight_now is set: its color, how far
## it reaches, how many fading rings it is drawn with, and the seconds one
## pulse takes.
const GLOW_COLOR := Color.WHITE
const GLOW_WIDTH := 12.0
const GLOW_STEPS := 4
const GLOW_PERIOD := 1.0
## Background color of the card for each card type. Dark enough that the
## white text stays readable.
const TYPE_COLORS : Dictionary[CardData.Type, Color] = {
	CardData.Type.CREATURE: Color(0.2, 0.42, 0.22),
	CardData.Type.MODIFIER: Color(0.2, 0.3, 0.55),
	CardData.Type.INSTANCE: Color(0.55, 0.48, 0.12),
}
## Icon shown in the middle of the card for each card type.
const TYPE_ICONS : Dictionary[CardData.Type, Texture2D] = {
	CardData.Type.CREATURE: preload("res://assets/creature.svg"),
	CardData.Type.MODIFIER: preload("res://assets/modifier.svg"),
	CardData.Type.INSTANCE: preload("res://assets/instance.svg"),
}
## Border color of the card for each rarity. Kept clear of Shift.COLORS, which
## the highlight borders use.
const RARITY_COLORS : Dictionary[CardData.Rarity, Color] = {
	CardData.Rarity.COMMON: Color(0.6, 0.6, 0.6),
	CardData.Rarity.UNCOMMON: Color(0.45, 0.85, 1.0),
	CardData.Rarity.RARE: Color(0.75, 0.4, 1.0),
	CardData.Rarity.LEGENDARY: Color(1.0, 0.55, 0.1),
}
## The card scene, which create() instances.
const SCENE_PATH := "res://scenes/card.tscn"
## Background color of a face-down card.
const BACK_COLOR := Color(0.25, 0.12, 0.3)
## Border color of a face-down card, which hides its rarity.
const BACK_BORDER_COLOR := Color(0.8, 0.8, 0.8)
## How far each card attached to this one sticks out above the card in front
## of it, so the top of every attached card shows.
const ATTACHED_OFFSET := 40.0

# The card scene, loaded by the first create() and kept: a loaded resource
# leaves the cache once nothing references it, and card nodes don't, so
# without this every card created would load and parse the scene again
# (about five times the cost of instancing it).
static var _scene : PackedScene

# Text shown on the card: the day stat and ability on top, the night ones at
# the bottom.
@onready var _day_stat_label : Label = $DayStat
@onready var _day_ability_label : Label = $DayAbility
@onready var _name_label : Label = $Name
@onready var _night_stat_label : Label = $NightStat
@onready var _night_ability_label : Label = $NightAbility
# DAMAGE_ICON or LIFE_ICON, left of each stat.
@onready var _day_stat_icon : TextureRect = $DayStatIcon
@onready var _night_stat_icon : TextureRect = $NightStatIcon
# A shield right of each stat, shown while the card is protected in that
# shift or will be (shows_protection()), dimmed like the ability for the
# inactive shift.
@onready var _day_protected_icon : TextureRect = $DayProtectedIcon
@onready var _night_protected_icon : TextureRect = $NightProtectedIcon
# The card type's icon (TYPE_ICONS) or icon_override, in the middle of the
# card, or back_icon while it is face down.
@onready var _type_icon : Sprite2D = $Icon
# Tilts the hovered card, lifts it off the table and flies it into play.
@onready var _motion : CardMotion = $Motion

# Effects (StatModifier, Protection) that last until removed.
var _permanent_effects := CardEffects.new()
# Effects removed when the card leaves a shift, by that shift (their scope).
# A modifier may count towards the other shift's stat: a buff to the night
# stat given in the day is the day's life and is gone at night. Kept per
# scope (not one "current" set) because a neighbour may add a buff for the
# new shift before this card has switched to it; switching only clears the
# other shift's set, so that buff survives.
var _shift_effects : Dictionary[Shift.Type, CardEffects] = {
	Shift.Type.DAY: CardEffects.new(),
	Shift.Type.NIGHT: CardEffects.new(),
}

# This card's own copy of the scene's panel stylebox, which every card shares,
# so its background and border can be tinted.
var _style : StyleBoxFlat

# True while this card is attached to a creature and under the mouse: it is
# drawn in front of the creature so it can be read (_layout_attached()).
var _shown_in_front := false

# The shift this card's abilities were last applied for.
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY
# True while a non-persistent card (INSTANCE) is triggering its ability, before
# it resolves (apply_shift()).
var _resolving := false

# --- Lifecycle ---

## Returns a new card made from the card scene for `p_data`, not yet in the
## tree. Loaded, not preloaded: the scene uses this script.
static func create(p_data: CardData) -> Card:
	if _scene == null:
		_scene = load(SCENE_PATH) as PackedScene
	var card := _scene.instantiate() as Card
	card.data = p_data
	return card

## Returns a new card for `p_data` that is only shown, not about to be played
## (a pile's card in the CardViewer, a reward card): the current shift dims
## nothing on it (shows_current_shift).
static func create_for_display(p_data: CardData) -> Card:
	var card := create(p_data)
	card.shows_current_shift = false
	return card

## Returns a new card, not yet in the tree, that looks like this one does
## now: the same face, its current stats, its shields (shows_protection()),
## damage taken and dimmed shift. It
## is only for showing (CardViewer): it isn't in play, so it never triggers
## or reacts to shifts.
func create_copy() -> Card:
	var copy := create(data)
	copy.revealed = revealed
	copy.icon_override = icon_override
	copy.back_icon = back_icon
	for shift : Shift.Type in Shift.Type.values():
		var change := get_stat(shift) - get_base_stat(shift)
		if change != 0:
			copy.add_stat_modifier(StatModifier.new(change), shift)
		if shows_protection(shift):
			copy.add_protection(Protection.new(), shift)
	copy.damage_taken = damage_taken
	copy._has_active_shift = _has_active_shift
	copy._active_shift = _active_shift
	return copy

func _ready() -> void:
	set_process(highlight_now)
	_style = get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	add_theme_stylebox_override(&"panel", _style)
	_update_face()
	# Every card, in play or not, dims the ability of the shift that won't
	# trigger. Cards in play also react to shifts through apply_shift, which
	# PlayArea calls in priority order.
	EventBus.shifted.connect(_on_shifted)
	mouse_entered.connect(hover_started.emit)
	mouse_exited.connect(hover_ended.emit)
	hover_started.connect(_show_in_front.bind(true))
	hover_ended.connect(_show_in_front.bind(false))
	child_order_changed.connect(_layout_attached)
	child_order_changed.connect(_on_attached_changed)

func _process(_delta: float) -> void:
	queue_redraw()

# Runs while the card is still a child of its play area. Leaving play (e.g.
# returning to the hand) drops every modifier and protection on the card,
# permanent ones included, and clears the active shift so it triggers again if played again.
# Reparenting a node exits and re-enters the tree, so moving a card out of a
# play area always passes through here.
func _exit_tree() -> void:
	if is_in_play():
		# First, so the label refreshes below already see the card out of play.
		_has_active_shift = false
		clear_effects()
		damage_taken = 0

# --- Input ---

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		pressed.emit()
	else:
		released.emit()
	accept_event()

# --- Motion ---

## Lifts the card off the table to drag it: it tilts with how it is moved
## until it is put down or lands (CardMotion).
func pick_up() -> void:
	_motion.pick_up()

## Lowers a lifted card back onto the table gently over `seconds`, e.g. while
## it flies back to the hand.
func put_down(seconds: float) -> void:
	_motion.put_down(seconds)

## Flies the card from `from` (the global top-left corner it was drawn at) to
## where it now is, and drops it onto the table with a clunk (landed). Its
## position is already final: only its drawing catches up. Used when it is
## played (PlayArea.play_card()).
func land_from(from: Vector2) -> void:
	_motion.land_from(from)

## True while the card flies to its place and lands (land_from()).
func is_landing() -> bool:
	return _motion.is_landing()

# --- Play area ---

## True if the card is in play: a child of a PlayArea, or attached to a card
## in play.
func is_in_play() -> bool:
	return get_play_area() != null

## The PlayArea this card is in, directly or through the creature it is
## attached to, or null if it isn't in play.
func get_play_area() -> PlayArea:
	var host := get_host()
	if host != null:
		return host.get_play_area()
	return get_parent() as PlayArea

## The card this card's abilities act from: the creature it is attached to,
## or the card itself if it isn't attached. A MODIFIER's "own stat" is its
## creature's, and its neighbours are its creature's neighbours.
func get_ability_anchor() -> Card:
	var host := get_host()
	return host if host != null else self

## Moves the card to its side's discard pile, where it flies onto the pile and
## is freed (DiscardPile.discard()). Used when an INSTANCE resolves and when a
## card is killed. The cards attached to it are discarded first: they leave
## play with it. The card is removed from its zone right away, not when it
## lands: other cards may trigger later in the same shift and must not see it
## as a neighbour. Leaving the tree first also lets abilities clean up
## (tree_exiting) before card_discarded is emitted. If the zone has no side or
## its side has no pile, the card is only freed.
func discard() -> void:
	for attached in get_attached_cards():
		attached.discard()
	var zone := get_ability_anchor().get_parent() as SideNode
	if zone == null:
		queue_free()
		return
	var from := global_position
	get_parent().remove_child(self)
	show_behind_parent = false
	var pile := DiscardPile.get_for_side(zone.side)
	if pile != null:
		pile.discard(self, from)
	else:
		queue_free()

# --- Attached cards ---

## The creature this card is attached to (is_played_on_creature()),
## or null if it isn't attached.
func get_host() -> Card:
	return get_parent() as Card

## The cards attached to this one, oldest first.
func get_attached_cards() -> Array[Card]:
	return get_child_cards(self)

## This card and the face-up cards attached to it: the cards whose abilities
## act from it (get_ability_anchor()). Face-down cards' abilities don't count
## until they are revealed.
func get_ability_sources() -> Array[Card]:
	var sources : Array[Card] = []
	for source : Card in [self] + get_attached_cards():
		if source.revealed:
			sources.append(source)
	return sources

## Returns `node`'s Card children in child order.
static func get_child_cards(node: Node) -> Array[Card]:
	var cards : Array[Card] = []
	for child in node.get_children():
		var card := child as Card
		if card != null:
			cards.append(card)
	return cards

# Attached cards' abilities count for the shield (shows_protection()). Not
# while the card is out of the tree: a card being freed has left it before its
# children, its labels included, are freed, and a card out of play has no
# attached cards.
func _on_attached_changed() -> void:
	if is_inside_tree():
		_update_labels()

# Stacks the attached cards behind this card, each sticking out further above
# it, the most recently attached closest. The one under the mouse is drawn in
# front of this card and of the other attached cards instead, so it can be
# read.
func _layout_attached() -> void:
	var attached := get_attached_cards()
	for i in attached.size():
		var card := attached[i]
		card.show_behind_parent = not card._shown_in_front
		card.z_index = 1 if card._shown_in_front else 0
		card.position = Vector2(0.0, -ATTACHED_OFFSET * (attached.size() - i))

# Brings this card in front of the creature it is attached to while it is
# hovered. Does nothing for a card that isn't attached.
func _show_in_front(shown: bool) -> void:
	var host := get_host()
	if host == null:
		return
	_shown_in_front = shown
	host._layout_attached()

# An attached card stacked behind its creature only takes the mouse on the
# strip of it that shows above the card in front (ATTACHED_OFFSET high), so
# it doesn't take hovers from the cards covering it. Once it is shown in
# front, the whole card does, so it stays shown while the mouse is on it.
func _has_point(point: Vector2) -> bool:
	var height := size.y
	if get_host() != null and not _shown_in_front:
		height = ATTACHED_OFFSET
	return Rect2(0.0, 0.0, size.x, height).has_point(point)

# --- Stats ---

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	var total := get_base_stat(shift)
	for effect in _effects_for(shift):
		var modifier := effect as StatModifier
		if modifier != null:
			total += modifier.amount
	return total

## The damage this card deals in `shift`: its stat for that shift. Only
## CREATURE cards have stats, so other cards deal 0.
func get_damage(shift: Shift.Type) -> int:
	return get_stat(shift)

## The card's full life in `shift`: the other shift's stat. Damage taken
## doesn't lower it; see get_life().
func get_max_life(shift: Shift.Type) -> int:
	return get_stat(Shift.opposite(shift))

## The card's remaining life in `shift`: get_max_life() minus damage_taken.
## Can be negative once more damage was taken than the card has life.
func get_life(shift: Shift.Type) -> int:
	return get_max_life(shift) - damage_taken

## True if the card has no life left in `shift` (below 1).
func is_depleted(shift: Shift.Type) -> bool:
	return get_life(shift) < 1

## Adds `amount` to damage_taken.
func take_damage(amount: int) -> void:
	damage_taken += amount

## Removes all damage taken.
func heal() -> void:
	damage_taken = 0

# --- Modifiers ---

## Adds a modifier that applies in both shifts until it is removed.
func add_modifier(modifier: StatModifier) -> void:
	for shift : Shift.Type in Shift.Type.values():
		add_stat_modifier(modifier, shift)

## Adds a modifier that only counts towards the given shift's stat, and,
## unlike add_shift_modifier(), lasts until it is removed.
func add_stat_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	_add_effect(_permanent_effects, modifier, shift)

## Adds a modifier that counts towards `stat`'s stat and is removed when this
## card leaves `scope`, the shift it was given in. Call it once per stat for
## a modifier that counts towards both.
func add_shift_modifier(modifier: StatModifier, stat: Shift.Type, scope: Shift.Type) -> void:
	_add_effect(_shift_effects[scope], modifier, stat)

func remove_modifier(modifier: StatModifier) -> void:
	_remove_effect(modifier)

## Removes every modifier and protection.
func clear_effects() -> void:
	_permanent_effects.clear()
	for shift : Shift.Type in _shift_effects:
		_shift_effects[shift].clear()
	_update_labels()

# Every effect that counts in `shift`, whatever its lifetime.
func _effects_for(shift: Shift.Type) -> Array[RefCounted]:
	var effects : Array[RefCounted] = []
	effects.append_array(_permanent_effects.get_for(shift))
	for scope : Shift.Type in _shift_effects:
		effects.append_array(_shift_effects[scope].get_for(shift))
	return effects

func _add_effect(effects: CardEffects, effect: RefCounted, shift: Shift.Type) -> void:
	effects.add(effect, shift)
	_update_labels()

func _remove_effect(effect: RefCounted) -> void:
	_permanent_effects.erase(effect)
	for shift : Shift.Type in _shift_effects:
		_shift_effects[shift].erase(effect)
	_update_labels()

# --- Protection ---

## True if attacks on this card deal no damage in `shift` (Combat): it has a
## Protection for that shift.
func is_protected(shift: Shift.Type) -> bool:
	return _effects_for(shift).any(func(effect: RefCounted) -> bool: return effect is Protection)

## Protects the card in `shift` until `protection` is removed.
func add_protection(protection: Protection, shift: Shift.Type) -> void:
	_add_effect(_permanent_effects, protection, shift)

## Protects the card in `shift` until it leaves that shift or `protection` is
## removed.
func add_shift_protection(protection: Protection, shift: Shift.Type) -> void:
	_add_effect(_shift_effects[shift], protection, shift)

func remove_protection(protection: Protection) -> void:
	_remove_effect(protection)

## True if the card shows the shield for `shift`: it is protected in that
## shift, or it is a card in play, not attached to another, and a face-up
## ability acting from it will protect it once `shift` comes back
## (get_ability_sources(), Ability.protects()). Without the second part, a
## creature's own protect, which only lasts for its shift, would show no
## shield in the other shift, while a permanent protection (from an INSTANCE)
## would, so the player couldn't tell which creatures are safe next shift.
## The shield for the inactive shift is dimmed either way (_update_labels()).
func shows_protection(shift: Shift.Type) -> bool:
	if is_protected(shift):
		return true
	if not is_in_play() or get_host() != null or not _is_inactive_shift(shift):
		return false
	for source in get_ability_sources():
		var ability := source.get_ability(shift)
		if ability != null and ability.protects(self, shift):
			return true
	return false

# --- Abilities ---

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: removes the modifiers and
## protections scoped to every other shift, then triggers this shift's ability. Does nothing if the card is
## already in this shift, so modifiers never stack, or if it is face down
## (see revealed). A non-persistent card (INSTANCE) in play then resolves: it
## is discarded. It triggers only once: while its ability runs it ignores
## further shifts. Otherwise an INSTANCE that shifts (ShiftAbility) would
## react to its own shift, which is announced before it is discarded, and its
## other shift's ability would shift straight back.
func apply_shift(shift: Shift.Type) -> void:
	if not revealed or _resolving or (_has_active_shift and _active_shift == shift):
		return
	for other : Shift.Type in Shift.Type.values():
		if other != shift:
			_shift_effects[other].clear()
	_has_active_shift = true
	_active_shift = shift
	# After the active shift changes, which decides the life stat's label.
	_update_labels()

	var resolves := data != null and not data.is_persistent()
	var ability := get_ability(shift)
	if ability != null:
		_resolving = resolves
		ability.trigger_ability(self, shift)
		_resolving = false
	if resolves and is_in_play():
		discard()

## Applies the shift token's current shift (apply_shift()). Does nothing if
## there is no shift token.
func apply_current_shift() -> void:
	var token := ShiftToken.get_shift_token()
	if token != null:
		apply_shift(token.shift_type)

## True if the card, played now, goes on a creature: CardData.is_played_on_creature()
## for the shift token's current shift, or for DAY (the shift a game starts
## in) if there is no shift token.
func is_played_on_creature() -> bool:
	var token := ShiftToken.get_shift_token()
	return data.is_played_on_creature(token.shift_type if token != null else Shift.Type.DAY)

# --- Labels ---

# Shows the card's front, its name, its background tinted by card type, its
# border by rarity and its icon picked by card type (unless icon_override is
# set), or its back with no text and only back_icon.
func _update_face() -> void:
	_name_label.text = data.display_name if revealed and data != null else ""
	if not revealed:
		_style.bg_color = BACK_COLOR
		_style.border_color = BACK_BORDER_COLOR
		_type_icon.texture = back_icon
	elif data != null:
		_style.bg_color = TYPE_COLORS[data.type]
		_style.border_color = RARITY_COLORS[data.rarity]
		_type_icon.texture = icon_override if icon_override != null else TYPE_ICONS[data.type]
	else:
		_type_icon.texture = null
	_type_icon.visible = _type_icon.texture != null
	_update_labels()

# Shows each shift's current stat (with modifiers), the shield icon
# (shows_protection()), and its ability text, with the shield and text
# dimmed for the inactive shift. The stat is hidden on cards without stats,
# and everything on a face-down card.
# While the card is damaged, the life stat shows the remaining life over the
# full life. Each stat shows DAMAGE_ICON or LIFE_ICON, following the same
# shift as the dimmed ability (_is_inactive_shift()), and no icon without one,
# its number then taking the icon's place.
# Called whenever a modifier, the damage, the shift or the attached cards
# change. Does nothing
# before the card is ready (e.g. a copy being set up, create_copy()): _ready
# shows them.
func _update_labels() -> void:
	if not is_node_ready():
		return
	_update_shift_labels(Shift.Type.DAY, _day_stat_label, _day_stat_icon, _day_protected_icon,
			_day_ability_label)
	_update_shift_labels(Shift.Type.NIGHT, _night_stat_label, _night_stat_icon,
			_night_protected_icon, _night_ability_label)

func _update_shift_labels(shift: Shift.Type, stat_label: Label, stat_icon: TextureRect,
		protected_icon: TextureRect, ability_label: Label) -> void:
	stat_label.visible = revealed and data != null and data.has_stats()
	stat_icon.visible = stat_label.visible and _has_current_shift()
	stat_label.position.x = stat_icon.position.x
	if stat_icon.visible:
		stat_label.position.x += stat_icon.size.x + STAT_ICON_GAP
	stat_icon.texture = LIFE_ICON if _is_inactive_shift(shift) else DAMAGE_ICON
	protected_icon.visible = revealed and shows_protection(shift)
	var alpha := INACTIVE_SHIFT_ALPHA if _is_inactive_shift(shift) else 1.0
	protected_icon.modulate.a = alpha
	ability_label.visible = revealed
	var stat := get_stat(shift)
	var base_stat := get_base_stat(shift)
	stat_label.text = str(stat)
	var is_life := _has_active_shift and shift != _active_shift
	if is_life and damage_taken > 0:
		stat_label.text = "%d/%d" % [stat - damage_taken, stat]
		stat_label.add_theme_color_override("font_color", DAMAGED_STAT_COLOR)
	elif stat > base_stat:
		stat_label.add_theme_color_override("font_color", BUFFED_STAT_COLOR)
	elif stat < base_stat:
		stat_label.add_theme_color_override("font_color", DEBUFFED_STAT_COLOR)
	else:
		stat_label.remove_theme_color_override("font_color")
	var ability := get_ability(shift)
	ability_label.text = ability.get_description(data, shift) if ability != null else ""
	ability_label.modulate.a = alpha

func _on_shifted(_shift: Shift.Type) -> void:
	_update_labels()

# True if the card has a shift its ability triggers for: its active shift in
# play, or the shift token's current one for any other card.
func _has_current_shift() -> bool:
	return _has_active_shift or (shows_current_shift and ShiftToken.get_shift_token() != null)

# True if this card's ability for `shift` won't trigger: a card in play
# triggers for its active shift, any other card for the shift token's current
# shift once it is played (unless shows_current_shift is off). Nothing is
# dimmed without either.
func _is_inactive_shift(shift: Shift.Type) -> bool:
	if _has_active_shift:
		return shift != _active_shift
	if not shows_current_shift:
		return false
	var token := ShiftToken.get_shift_token()
	return token != null and shift != token.shift_type

# --- Highlight ---

## Removes both the borders and the glow.
func clear_highlight() -> void:
	highlight_shifts = []
	highlight_now = false

# Runs after the Panel draws its background and before the child labels, so
# the borders sit on the background without covering the text.
func _draw() -> void:
	if highlight_now:
		_draw_glow()
	for i in highlight_shifts.size():
		# A stroke is centred on the rect's edge; inset it to stay inside,
		# each further shift's border inside the previous one.
		var inset := Vector2.ONE * HIGHLIGHT_WIDTH * (i + 0.5)
		draw_rect(Rect2(inset, size - inset * 2.0),
				Shift.COLORS[highlight_shifts[i]], false, HIGHLIGHT_WIDTH)

# Rings outside the card that fade outwards, their brightness pulsing over
# time.
func _draw_glow() -> void:
	var seconds := Time.get_ticks_msec() / 1000.0
	var pulse := lerpf(0.3, 1.0, (sin(seconds * TAU / GLOW_PERIOD) + 1.0) / 2.0)
	var ring_width := GLOW_WIDTH / GLOW_STEPS
	for i in GLOW_STEPS:
		var grow := Vector2.ONE * ring_width * (i + 0.5)
		var color := GLOW_COLOR
		color.a = pulse * (1.0 - float(i) / GLOW_STEPS)
		draw_rect(Rect2(-grow, size + grow * 2.0), color, false, ring_width)
