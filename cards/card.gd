## The one generic card scene. Its definition is `data` (a shared CardData);
## the node holds only per-card runtime state: stat modifiers, armor, thorns,
## on-hit effects, statuses (poison, brittle, frail), piercings, damage taken, the active shift and whether it is face up. It stays generic: it exposes
## modifier primitives and signals and never knows about concrete abilities.
## In play it is a child of a PlayArea, or of a creature it is attached to
## (get_host(), get_attached_cards()); only cards in play react to shifts
## (apply_shift(), driven by PlayArea). Leaving play clears its modifiers,
## piercings, damage and active shift. A card that leaves play for good goes through
## discard(). What it shows (its face, stats and ability text) is drawn by its
## CardFace child, its highlight by its CardHighlight child. Its tilt, height
## off the table and flight into play are drawn by its CardMotion child.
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
## Emitted when the abilities triggered for the active shift stop acting:
## the card switches to another shift (apply_shift()) or leaves play. An
## ability that keeps acting while its trigger lasts connects to it then.
signal trigger_ended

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
		_update_face()
		if revealed and is_in_play():
			apply_current_shift()
		if revealed:
			turned_face_up.emit()

## Fills the card while it is face down, like CardData.art on its front, e.g.
## the monster's card back (Monster). A plain back if null.
var back_art : Texture2D:
	set(value):
		back_art = value
		_update_face()
## Shown face up in place of CardData.art when the card has none, e.g. the
## generic art on the monster's starting card (Monster). Set by whoever creates the card,
## since CardData is shared and doesn't know whose card it is.
var default_art : Texture2D:
	set(value):
		default_art = value
		_update_face()
## Used face up in place of its type's color (CardFace.TYPE_COLORS) for its
## background and art tint, e.g. CardFace.MONSTER_STARTING_COLOR on the
## monster's starting card (Monster). None while transparent. Set by whoever
## creates the card, like default_art.
var type_color_override := Color.TRANSPARENT:
	set(value):
		type_color_override = value
		_update_face()
## Face up, swaps the light and dark parts of its art before tinting it
## (art_tint.gdshaderinc's `invert`), e.g. on the monster's starting card
## (Monster). Set by whoever creates the card, like default_art.
var invert_art := false:
	set(value):
		invert_art = value
		_update_face()

## The shifts in which a dragged card's ability would change this card, in
## Shift.Type order. A border in each shift's color is drawn for each one,
## nested if there are both (Shift.COLORS). Empty for no border. Drawn by its
## CardHighlight child.
var highlight_shifts : Array[Shift.Type] = []:
	set(value):
		if highlight_shifts != value:
			highlight_shifts = value
			if is_node_ready():
				_highlight.update_highlight()

## True if the dragged card's ability for the current shift would change this
## card, so the change happens as soon as it is dropped. Drawn as a pulsing
## glow around the card, like highlight_shifts.
var highlight_now := false:
	set(value):
		if highlight_now != value:
			highlight_now = value
			if is_node_ready():
				_highlight.update_highlight()
## A pulsing glow around the card in this color, e.g. red on the monster's
## starting card while it is on its last life (Monster). None while
## transparent. highlight_now's glow shows instead while it is set. Not
## cleared by clear_highlight().
var glow_color := Color.TRANSPARENT:
	set(value):
		if glow_color != value:
			glow_color = value
			if is_node_ready():
				_highlight.update_highlight()

## False for a card that is only shown, not about to be played
## (create_for_display()): unless it has an active shift, the shift token's
## shift dims nothing on it (abilities, defense icons) and its stats show no damage
## or armor icon, so e.g. a discarded card doesn't look as if the current shift
## applies to it. Set it before the card is ready.
var shows_current_shift := true

## Damage taken since the card was last healed. It counts against the card's
## life (get_life()), which is the same in both shifts, so it is a plain
## count rather than a StatModifier: a modifier sits on one shift's stat, and
## nothing changes life. It stays from turn to turn: only leaving play heals,
## and the monster card heals when it reveals a card (Combat).
var damage_taken := 0:
	set(value):
		damage_taken = value
		update_labels()

## Draw order of a card moving across the board (dragged, attacking, flying to
## or from a pile): above the cards around it and the play areas, which come
## later in the scene tree.
const MOVING_Z_INDEX := 10
## The card scene, which create() instances.
const SCENE_PATH := "res://cards/card.tscn"
## How far each card attached to this one sticks out above the card in front
## of it while the stack is spread out (hovered), so the top of every attached
## card shows.
const ATTACHED_OFFSET := 40.0
## How far the whole stack of attached cards sticks out above this card while
## it is squeezed together (not hovered), however many cards it holds
## (get_attached_offset()).
const MAX_ATTACHED_HEIGHT := 20.0
## How long the stack of attached cards takes to spread out or squeeze back.
const ATTACHED_EXPAND_DURATION := 0.15

# The card scene, loaded by the first create() and kept: a loaded resource
# leaves the cache once nothing references it, and card nodes don't, so
# without this every card created would load and parse the scene again
# (about five times the cost of instancing it).
static var _scene : PackedScene

# Shows the card's face, stats and ability text.
@onready var _face : CardFace = $Face
# Draws the borders and glow of highlight_shifts, highlight_now and
# glow_color.
@onready var _highlight : CardHighlight = $Highlight
# Tilts the hovered card, lifts it off the table and flies it into play.
@onready var _motion : CardMotion = $Motion

# Every StatModifier, Armor, Thorns, OnHit, status (Poison, Brittle, Frail)
# and Piercing on the card, by lifetime and shift.
var _effects := CardEffects.new()

# True while the mouse is on this card (hover_started to hover_ended). A
# hovered attached card is drawn in front of its creature so it can be read
# (_layout_attached()), and hovering a creature or its attached cards spreads
# the stack out (_update_attached_expansion()).
var _hovered := false
# How far the attached cards are spread out: 0 squeezed into
# MAX_ATTACHED_HEIGHT, 1 each sticking out ATTACHED_OFFSET. Changed only by
# _update_attached_expansion().
var _attached_expansion := 0.0:
	set(value):
		_attached_expansion = value
		_layout_attached()
# Whether the stack is spreading out (or spread), and the tween moving
# _attached_expansion there.
var _attached_expanded := false
var _attached_tween : Tween

# The shift this card's abilities were last applied for.
var _has_active_shift := false
var _active_shift : Shift.Type = Shift.Type.DAY
# True while a non-persistent card (INSTANCE) is triggering its ability, before
# it resolves (apply_shift()).
var _resolving := false
# What the ability triggered for the active shift does when the row changes
# (react_to_row(), on_row_changed()). Cleared when the next shift is applied
# and when the card leaves play.
var _row_reactions : Array[Callable] = []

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
## now: the same face, its current stats, armor, thorns, statuses (poison,
## brittle, frail), its piercing, damage taken and dimmed shift. It
## is only for showing (CardViewer): it isn't in play, so it never triggers
## or reacts to shifts.
func create_copy() -> Card:
	var copy := create(data)
	copy.revealed = revealed
	copy.glow_color = glow_color
	copy.back_art = back_art
	copy.default_art = default_art
	copy.type_color_override = type_color_override
	copy.invert_art = invert_art
	for shift : Shift.Type in Shift.Type.values():
		var change := get_stat(shift) - get_base_stat(shift)
		if change != 0:
			copy.add_stat_modifier(StatModifier.new(change), shift)
		# The armor before brittleness, so that the copy's Brittle lowers it
		# the same way.
		var copied : Array[StatModifier] = [Armor.new(_effects.get_sum(Armor, shift)),
				Thorns.new(get_thorns(shift)), Poison.new(get_poison(shift)),
				Brittle.new(get_brittle(shift)), Frail.new(get_frail(shift))]
		for modifier in copied:
			if modifier.amount != 0:
				copy.add_stat_modifier(modifier, shift)
		if pierces_armor(shift):
			copy.add_effect(Piercing.new(), shift)
	copy.damage_taken = damage_taken
	copy._has_active_shift = _has_active_shift
	copy._active_shift = _active_shift
	copy.shows_current_shift = shows_current_shift
	return copy

func _ready() -> void:
	# Its own copy of the scene's panel stylebox, which every card shares, so
	# its background, border (CardFace) and shadow (CardMotion) can change.
	add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat)
	_update_face()
	mouse_entered.connect(hover_started.emit)
	mouse_exited.connect(hover_ended.emit)
	hover_started.connect(_set_hovered.bind(true))
	hover_ended.connect(_set_hovered.bind(false))
	child_order_changed.connect(_layout_attached)
	child_order_changed.connect(_on_attached_changed)

# Runs while the card is still a child of its play area. Leaving play (e.g.
# returning to the hand) drops every modifier and piercing on the card,
# permanent ones included, and clears the active shift so it triggers again if played again.
# Reparenting a node exits and re-enters the tree, so moving a card out of a
# play area always passes through here.
func _exit_tree() -> void:
	# Moving to another zone may not end the hover; a card dropped onto a
	# creature must start out stacked behind it.
	_hovered = false
	if is_in_play():
		if _has_active_shift:
			trigger_ended.emit()
		# First, so the label refreshes below already see the card out of play.
		_has_active_shift = false
		_row_reactions.clear()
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
## (tree_exiting) before card_discarded is emitted. The cards left in its row
## react to the change once it is out (PlayArea.react_to_row_change()). If the
## zone has no side or its side has no pile, the card is only freed.
func discard() -> void:
	for attached in get_attached_cards():
		attached.discard()
	var zone := get_ability_anchor().get_parent() as SideNode
	if zone == null:
		queue_free()
		return
	var from := global_position
	get_parent().remove_child(self)
	var play_area := zone as PlayArea
	if play_area != null:
		play_area.react_to_row_change()
	show_behind_parent = false
	var pile := DiscardPile.get_for_side(zone.side)
	if pile != null:
		pile.discard(self, from)
	else:
		queue_free()

## Kills the card: discards it (discard()) and emits EventBus.killed for the
## side of the play area it was in. Combat and abilities that kill go through
## it, so every kill counts the same (TurnManager wins the game on the
## monster's). A card that isn't in play is only discarded.
func kill() -> void:
	var play_area := get_play_area()
	discard()
	if play_area != null:
		EventBus.killed.emit(play_area.side)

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

# A hovered card that leaves spreads the stack no more. Not while the card is
# out of the tree: a card being freed has left it before its children are
# freed, and a card out of play has no attached cards.
func _on_attached_changed() -> void:
	if is_inside_tree():
		_update_attached_expansion()

## How far each card attached to this one sticks out above the card in front
## of it. Squeezed together, the whole stack sticks out MAX_ATTACHED_HEIGHT;
## spread out (hovered), each card sticks out ATTACHED_OFFSET, and it eases
## between the two (_attached_expansion).
func get_attached_offset() -> float:
	var count := get_attached_cards().size()
	if count == 0:
		return ATTACHED_OFFSET
	var height := lerpf(MAX_ATTACHED_HEIGHT, ATTACHED_OFFSET * count, _attached_expansion)
	return minf(ATTACHED_OFFSET, height / count)

# Stacks the attached cards behind this card, each sticking out further above
# it (get_attached_offset()), the most recently attached closest. The hovered
# one is drawn in front of this card and of the other attached cards instead,
# so it can be read.
func _layout_attached() -> void:
	var attached := get_attached_cards()
	var offset := get_attached_offset()
	for i in attached.size():
		var card := attached[i]
		card.show_behind_parent = not card._hovered
		card.z_index = 1 if card._hovered else 0
		card.position = Vector2(0.0, -offset * (attached.size() - i))

# Brings an attached card in front of its creature while it is hovered, and
# spreads out or squeezes back the stack the hovered card is in.
func _set_hovered(hovered: bool) -> void:
	_hovered = hovered
	var host := get_host()
	var stack_owner := self if host == null else host
	stack_owner._layout_attached()
	# Deferred: moving the mouse from the creature onto one of its attached
	# cards ends one hover and starts the other in the same frame, and the
	# stack should stay spread out rather than start to squeeze back.
	stack_owner._update_attached_expansion.call_deferred()

# Spreads the attached cards out while this card or one of them is hovered,
# and squeezes them back together once none is, with a tween.
func _update_attached_expansion() -> void:
	var expanded := _hovered or get_attached_cards().any(func(card: Card) -> bool: return card._hovered)
	if expanded == _attached_expanded or not is_inside_tree():
		return
	_attached_expanded = expanded
	if _attached_tween != null:
		_attached_tween.kill()
	var target := 1.0 if expanded else 0.0
	if not Animations.enabled:
		_attached_expansion = target
		return
	_attached_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attached_tween.tween_property(self, ^"_attached_expansion", target, ATTACHED_EXPAND_DURATION)

# An attached card stacked behind its creature only takes the mouse on the
# strip of it that shows above the card in front (get_attached_offset()
# high), so it doesn't take hovers from the cards covering it. Once it is
# shown in front, the whole card does, so it stays shown while the mouse is
# on it.
func _has_point(point: Vector2) -> bool:
	var height := size.y
	var host := get_host()
	if host != null and not _hovered:
		height = host.get_attached_offset()
	return Rect2(0.0, 0.0, size.x, height).has_point(point)

# --- Stats ---

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	return get_base_stat(shift) + _effects.get_sum(StatModifier, shift)

## The damage this card deals in `shift`: its stat for that shift, less its
## frailty then (get_frail()), which never takes it below 0. A stat already
## below 0 stays as it is (a hit deals no less than 0, Combat). Only CREATURE
## cards have stats, so other cards deal 0.
func get_damage(shift: Shift.Type) -> int:
	var stat := get_stat(shift)
	return stat - clampi(get_frail(shift), 0, maxi(stat, 0))

## The card's full life: CardData.life, the same in both shifts, never below
## 1. Only damage kills a card (is_depleted()). Damage taken doesn't lower
## it; see get_life().
func get_max_life() -> int:
	return maxi(1, data.get_life()) if data != null else 1

## The card's remaining life: get_max_life() minus damage_taken. Can be
## negative once more damage was taken than the card has life.
func get_life() -> int:
	return get_max_life() - damage_taken

## True if the card has no life left (below 1).
func is_depleted() -> bool:
	return get_life() < 1

## The card's armor in `shift`: its other shift's stat (with modifiers), plus
## the sum of its Armors for `shift`, less its brittleness then
## (get_brittle()), never below 0. So damage and armor swap every shift: the
## day stat deals damage by day and is armor at night, and the night stat the
## other way round. A lowered stat (e.g. a drawback) lowers it too. Each
## attack on the card then deals that much less (get_hit_damage()).
func get_armor(shift: Shift.Type) -> int:
	return maxi(0, get_stat(Shift.opposite(shift)) + _effects.get_sum(Armor, shift) - get_brittle(shift))

## The card's thorns in `shift`: the sum of its Thorns for that shift, never
## below 0. Each attack that damages it then deals that much back to the
## attacker (Combat).
func get_thorns(shift: Shift.Type) -> int:
	return maxi(0, _effects.get_sum(Thorns, shift))

## The card's poison stacks (Poison) in `shift`: the same in both shifts. At
## the end of every round it takes that much damage (Combat.poison_tick()).
func get_poison(shift: Shift.Type) -> int:
	return _effects.get_sum(Poison, shift)

## The card's brittle stacks (Brittle) in `shift`: each lowers its armor then
## by 1 (get_armor()).
func get_brittle(shift: Shift.Type) -> int:
	return _effects.get_sum(Brittle, shift)

## The card's frail stacks (Frail) in `shift`: each lowers its damage then by
## 1 (get_damage()), not its armor.
func get_frail(shift: Shift.Type) -> int:
	return _effects.get_sum(Frail, shift)

## The damage an attack dealing `amount` does to this card in `shift`:
## `amount` minus its armor (get_armor()), never below 0. A `piercing` attack
## (pierces_armor()) ignores the armor. Only attacks are changed (Combat):
## take_damage() itself ignores armor.
func get_hit_damage(amount: int, shift: Shift.Type, piercing := false) -> int:
	if piercing:
		return maxi(0, amount)
	return maxi(0, amount - get_armor(shift))

## Adds `amount` to damage_taken.
func take_damage(amount: int) -> void:
	damage_taken += amount

## Removes all damage taken.
func heal() -> void:
	damage_taken = 0

# --- Modifiers ---

# Every modifier primitive below also takes an Armor, a Thorns, an OnHit or a
# status (Poison, Brittle, Frail): it changes the card's armor (get_armor()),
# thorns (get_thorns()), on-hit effects (get_on_hit()) or statuses for the
# given shift instead of its stat.

## Adds a modifier that applies in both shifts until it is removed.
func add_modifier(modifier: StatModifier) -> void:
	for shift : Shift.Type in Shift.Type.values():
		add_stat_modifier(modifier, shift)

## Adds a modifier that only counts towards the given shift's stat, and,
## unlike add_shift_modifier(), lasts until it is removed.
func add_stat_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	_effects.add(modifier, shift)
	update_labels()

## Adds a modifier that counts towards `stat`'s stat and is removed when this
## card leaves `scope`, the shift it was given in. Call it once per stat for
## a modifier that counts towards both.
func add_shift_modifier(modifier: StatModifier, stat: Shift.Type, scope: Shift.Type) -> void:
	_effects.add_scoped(modifier, stat, scope)
	update_labels()

func remove_modifier(modifier: StatModifier) -> void:
	remove_effect(modifier)

## Adds `effect`, a Piercing, counting in `shift` until it is removed.
func add_effect(effect: RefCounted, shift: Shift.Type) -> void:
	_effects.add(effect, shift)
	update_labels()

## Adds `effect`, a Piercing, counting in `shift` until the card leaves that
## shift or `effect` is removed.
func add_shift_effect(effect: RefCounted, shift: Shift.Type) -> void:
	_effects.add_scoped(effect, shift, shift)
	update_labels()

## Removes `effect` (any modifier or Piercing).
func remove_effect(effect: RefCounted) -> void:
	_effects.erase(effect)
	update_labels()

## Removes every modifier (armor, thorns, on-hit effects and statuses
## included) and piercing.
func clear_effects() -> void:
	_effects.clear()
	update_labels()

# --- Attack effects ---

## True if this card's attacks in `shift` ignore the defender's armor
## (get_hit_damage(), Combat): it has a Piercing for that shift.
func pierces_armor(shift: Shift.Type) -> bool:
	return _effects.has(Piercing, shift)

## The on-hit effects this card's attacks in `shift` give the defender
## (Combat, add_status()).
func get_on_hit(shift: Shift.Type) -> Array[OnHit]:
	var on_hit : Array[OnHit] = []
	for effect in _effects.get_all(OnHit, shift):
		on_hit.append(effect as OnHit)
	return on_hit

## Gives this card the status of one hit by an attacker with `on_hit` landed
## in `shift` (OnHit.create_status()), until it leaves play: stacks from
## every hit add up.
func add_status(on_hit: OnHit, shift: Shift.Type) -> void:
	var status := on_hit.create_status()
	for status_shift in on_hit.get_status_shifts(shift):
		_effects.add(status, status_shift)
	update_labels()

# --- Abilities ---

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: removes the modifiers and
## piercings scoped to every other shift, then triggers this shift's ability. Does nothing if the card is
## already in this shift, so modifiers never stack, or if it is face down
## (see revealed). A non-persistent card (INSTANCE) in play then resolves: it
## is discarded. It triggers only once: while its ability runs it ignores
## further shifts. Otherwise an INSTANCE that shifts (ShiftAbility) would
## react to its own shift, which is announced before it is discarded, and its
## other shift's ability would shift straight back.
func apply_shift(shift: Shift.Type) -> void:
	if not revealed or _resolving or (_has_active_shift and _active_shift == shift):
		return
	_effects.clear_scopes_except(shift)
	_row_reactions.clear()
	if _has_active_shift:
		trigger_ended.emit()
	_has_active_shift = true
	_active_shift = shift
	# After the active shift changes, which decides which stat shows as armor.
	update_labels()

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

## Calls `reaction` each time this card's play area's row changes
## (on_row_changed()), until the next shift is applied to the card or it
## leaves play. An ability calls it while it triggers, with a callable that
## holds what this trigger has done (Ability._affect_targets()); the card
## doesn't know what it does.
func react_to_row(reaction: Callable) -> void:
	_row_reactions.append(reaction)

## Runs the reactions of the ability triggered for the active shift
## (react_to_row()) after a change in this card's play area's row; PlayArea
## calls it. Does nothing while a non-persistent card resolves, or while a
## shift is being applied and this card hasn't switched to the shift token's
## new shift yet.
func on_row_changed() -> void:
	if not _has_active_shift or _resolving:
		return
	var token := ShiftToken.get_shift_token()
	if token != null and token.shift_type != _active_shift:
		return
	for reaction in _row_reactions.duplicate():
		reaction.call()

## True if the card's abilities were applied for a shift (apply_shift()) since
## it entered play.
func has_active_shift() -> bool:
	return _has_active_shift

## True if this card's ability for `shift` won't trigger: a card in play
## triggers for its active shift, any other card for the shift token's current
## shift once it is played (unless shows_current_shift is off). Nothing is
## inactive without either. Its ability text and defense icons for that shift
## are dimmed, and its stat for it shows its armor (CardFace).
func is_inactive_shift(shift: Shift.Type) -> bool:
	if _has_active_shift:
		return shift != _active_shift
	if not shows_current_shift:
		return false
	var token := ShiftToken.get_shift_token()
	return token != null and shift != token.shift_type

## True if the card, played now, goes on a creature: CardData.is_played_on_creature()
## for the shift token's current shift, or for DAY (the shift a game starts
## in) if there is no shift token.
func is_played_on_creature() -> bool:
	var token := ShiftToken.get_shift_token()
	return data.is_played_on_creature(token.shift_type if token != null else Shift.Type.DAY)

# --- Face ---

# Refreshes the whole face (CardFace.update_face()) when what the card looks
# like changes: face up or down, or its icons. Does nothing before the card is
# ready (e.g. a copy being set up, create_copy()): _ready shows it.
func _update_face() -> void:
	if is_node_ready():
		_face.update_face()

## Refreshes the face's labels (CardFace.update_labels()) whenever a modifier,
## the damage, the shift or the attached cards change. Does nothing before the
## card is ready, like _update_face().
func update_labels() -> void:
	if is_node_ready():
		_face.update_labels()

## What the face's row for `shift` shows (CardFace.get_shown_icons()), for
## the card viewer to explain.
func get_shown_icons(shift: Shift.Type) -> Array[AbilityText.FaceIcon]:
	return _face.get_shown_icons(shift)

## True if the face shows the card's life (CardFace.shows_life()), for the
## card viewer to explain.
func shows_life() -> bool:
	return _face.shows_life()

# --- Highlight ---

## Removes both the borders and the glow.
func clear_highlight() -> void:
	highlight_shifts = []
	highlight_now = false
