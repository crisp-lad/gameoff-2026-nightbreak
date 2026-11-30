## The one generic card scene. Its definition is `data` (a shared CardData);
## the node holds only per-card runtime state: its combat state (`stats`, a
## CreatureStats: stat modifiers, armor, thorns, on-hit effects, statuses
## (poison, brittle, frail), piercings and damage taken), the active shift and
## whether it is face up. It stays generic: it exposes
## modifier primitives and signals and never knows about concrete abilities.
## In play it is a child of a PlayArea, or of a creature it is attached to
## (get_host(), get_attached_cards()); only cards in play react to shifts
## (apply_shift(), driven by PlayArea). Leaving play clears its modifiers,
## piercings, damage and active shift. A card that leaves play for good goes through
## discard(). What it shows (its face, stats and ability text) is drawn by its
## CardFace child, its highlight by its CardHighlight child. Its tilt, height
## off the table and flight into play are drawn by its CardMotion child, and
## the cards attached to it are stacked by its CardStack child. When its
## abilities trigger, and whether it is used up, is kept by its CardTrigger.
class_name Card extends Panel

## Emitted when the mouse starts or stops pointing at the card.
signal hover_started
signal hover_ended
## Emitted when the left mouse button is pressed or released on the card.
## After a press the card keeps receiving mouse events until the button is
## released, even if the mouse has left it, so a release always follows.
signal pressed
signal released
## Emitted when the right mouse button is pressed on the card.
signal secondary_pressed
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
@export var data : CardData:
	set(value):
		data = value
		stats.data = value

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
## generic art on the monster's starting card (Monster), instead of its type's
## CardFace.DEFAULT_ARTS. Set by whoever creates the card, since CardData is
## shared and doesn't know whose card it is.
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
## Draws the card greyed out like a used-up card (CardFace), though it
## isn't one, e.g. the top card of a discard pile (DiscardPile). Set by
## whoever creates the card, like default_art.
var greyed_out := false:
	set(value):
		greyed_out = value
		_update_face()
## A non-persistent card (INSTANCE) in play that resolves stays where it is,
## used up (is_used_up()), instead of being discarded (apply_shift()): it
## never triggers again, and it is drawn greyed out (CardFace). E.g. the
## monster's deck cards (Monster). Set by whoever creates the card, like
## default_art.
var stays_when_resolved := false
## True for a player creature the player holds back: it skips its side's
## attacks (Combat.get_attackers()) but still defends. Changed only through
## PlayArea.set_held_back(); cleared when the card leaves play. Its face shows
## a badge (CardFace) and its play area slides it back from the row.
var held_back := false:
	set(value):
		if held_back != value:
			held_back = value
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

## Damage taken since the card was last healed (CreatureStats.damage_taken).
var damage_taken : int:
	get:
		return stats.damage_taken
	set(value):
		stats.damage_taken = value

## Draw order of a card moving across the board (dragged, attacking, flying to
## or from a pile): above the cards around it and the play areas, which come
## later in the scene tree.
const MOVING_Z_INDEX := 10
## The card scene, which create() instances.
const SCENE_PATH := "res://cards/card.tscn"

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
# Stacks the cards attached to this one behind it.
@onready var _stack : CardStack = $Stack

## The card's combat state and its rules: base stats from `data`, effects
## (modifiers, thorns, on-hit effects, statuses, piercings) and damage taken.
## The stat, damage and effect functions below forward to it. Combat resolves
## hits on it (AttackResolver), and a forecast on a copy of it
## (CreatureStats.copy()).
var stats := CreatureStats.new()

# True while the mouse is on this card (hover_started to hover_ended), see
# is_hovered().
var _hovered := false

# When the card's abilities trigger: its active shift, its row reactions,
# and whether it is resolving or used up.
var _trigger := CardTrigger.new(self)

# --- Lifecycle ---

func _init() -> void:
	stats.changed.connect(queue_labels)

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
## now: the same face, its current stats, thorns, statuses (poison,
## brittle, frail), on-hit effects, its pierce, damage taken, dimmed shift
## and whether it is held back. It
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
	copy.greyed_out = greyed_out
	copy.held_back = held_back
	for shift : Shift.Type in Shift.Type.values():
		var change := get_stat(shift) - get_base_stat(shift)
		if change != 0:
			copy.add_stat_modifier(StatModifier.new(change), shift)
		var copied : Array[StatModifier] = [Thorns.new(get_thorns(shift)), Poison.new(get_poison(shift)),
				Brittle.new(get_brittle(shift)), Frail.new(get_frail(shift)),
				Piercing.new(get_pierce(shift))]
		for on_hit in get_on_hit(shift):
			copied.append(OnHit.new(on_hit.status, on_hit.amount))
		for modifier in copied:
			if modifier.amount != 0:
				copy.add_stat_modifier(modifier, shift)
	copy.damage_taken = damage_taken
	copy._trigger.copy_active_shift(_trigger)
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
	_trigger.used_up.connect(_update_face)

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
		# First, so the label refreshes below already see the card out of play.
		_trigger.leave_play()
		clear_effects()
		damage_taken = 0
		held_back = false

# --- Input ---

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		secondary_pressed.emit()
		accept_event()
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		pressed.emit()
	else:
		released.emit()
	accept_event()

# --- Motion ---

## Lifts the card off the table to drag it: it tilts with how it is moved
## until it is put down or lands (CardMotion), with the pick-up sound.
func pick_up() -> void:
	_motion.pick_up()
	Audio.play_sfx(Audio.Sfx.CARD_PICK_UP)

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

## Draws only piece `piece` of the `grid` of pieces the card is torn into
## (CardMotion.tear()).
func tear(piece: int, grid: Vector2i, seed: float) -> void:
	_motion.tear(piece, grid, seed)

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

## The card this card's abilities act from: the creature it is attached to;
## for a card that goes on a creature (is_played_on_creature()) but sits in a
## row instead, the row's first creature; else the card itself. A MODIFIER's
## "own stat" is its creature's, and its neighbours are its creature's
## neighbours. Only a monster's revealed card sits in a row while going on a
## creature: it stays where it was face down (PlayArea.get_next_reveal()) and
## acts on the starting card. The player's cards that go on a creature are
## always attached, and the ones played into the row (e.g. a kill) act from
## themselves.
func get_ability_anchor() -> Card:
	var host := get_host()
	if host != null:
		return host
	var play_area := get_parent() as PlayArea
	if play_area != null and data != null and is_played_on_creature():
		var creatures := play_area.get_creatures()
		if not creatures.is_empty():
			return creatures[0]
	return self

## Moves the card to its side's discard pile, where it flies onto the pile and
## is freed (DiscardPile.discard()). Used when an INSTANCE resolves and when a
## card is killed. The cards attached to it are discarded first: they leave
## play with it. The card is removed from its zone right away, not when it
## lands: other cards may trigger later in the same shift and must not see it
## as a neighbour. Leaving the tree first also lets abilities clean up
## (tree_exiting) before card_discarded is emitted. The cards left in its row
## react to the change once it is out (PlayArea.react_to_row_change()). If the
## zone has no side or its side has no pile, the card is only freed: the
## monster's, which MonsterDefeat tears up on screen first.
## `sound` plays the discard sound as the card sets off for the pile (only a
## discard from the hand passes it, Hand._discard()).
func discard(sound := false) -> void:
	for attached in get_attached_cards():
		attached.discard()
	var zone := get_ability_anchor().get_parent() as SideNode
	if zone == null:
		queue_free()
		return
	var from := global_position
	var pile := DiscardPile.get_for_side(zone.side)
	if pile == null:
		# Before it leaves its row, so the copies take its place on screen.
		MonsterDefeat.play(self, zone)
	get_parent().remove_child(self)
	var play_area := zone as PlayArea
	if play_area != null:
		play_area.react_to_row_change()
	show_behind_parent = false
	if pile != null:
		pile.discard(self, from, sound)
	else:
		queue_free()

## Kills the card: logs it (EventBus.logged), discards it (discard()) and
## emits EventBus.killed for the side of the play area it was in. Combat and abilities that kill go through
## it, so every kill counts the same (TurnManager wins the game on the
## monster's). A card that isn't in play is only discarded.
func kill() -> void:
	var play_area := get_play_area()
	EventBus.logged.emit("%s is killed" % CombatLog.name_of(self))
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

## How far each card attached to this one sticks out above the card in front
## of it (CardStack.get_offset()).
func get_attached_offset() -> float:
	return _stack.get_offset()

## True while the mouse is on this card. A hovered attached card is drawn in
## front of its creature so it can be read, and hovering a creature or one of
## its attached cards spreads their stack out (CardStack).
func is_hovered() -> bool:
	return _hovered

# Tells the stack this card is in (its creature's if it is attached, else its
# own) that its hover changed.
func _set_hovered(hovered: bool) -> void:
	_hovered = hovered
	var host := get_host()
	(host if host != null else self)._stack.on_hover_changed()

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

# Each of these forwards to `stats` (CreatureStats), where its rule is
# documented.

func get_base_stat(shift: Shift.Type) -> int:
	return stats.get_base_stat(shift)

func get_stat(shift: Shift.Type) -> int:
	return stats.get_stat(shift)

## The damage this card deals in `shift` (CreatureStats.get_damage()).
func get_damage(shift: Shift.Type) -> int:
	return stats.get_damage(shift)

## The card's full life (CreatureStats.get_max_life()).
func get_max_life() -> int:
	return stats.get_max_life()

## The card's remaining life (CreatureStats.get_life()).
func get_life() -> int:
	return stats.get_life()

## True if the card has no life left (below 1).
func is_depleted() -> bool:
	return stats.is_depleted()

## The card's armor in `shift`: its other shift's stat, less its
## brittleness then (CreatureStats.get_armor()).
func get_armor(shift: Shift.Type) -> int:
	return stats.get_armor(shift)

## The card's thorns in `shift` (CreatureStats.get_thorns()).
func get_thorns(shift: Shift.Type) -> int:
	return stats.get_thorns(shift)

## The card's poison stacks in `shift`, given by hits landed in that shift
## (CreatureStats.get_poison()).
func get_poison(shift: Shift.Type) -> int:
	return stats.get_poison(shift)

## The card's brittle stacks in `shift` (CreatureStats.get_brittle()).
func get_brittle(shift: Shift.Type) -> int:
	return stats.get_brittle(shift)

## The card's frail stacks in `shift` (CreatureStats.get_frail()).
func get_frail(shift: Shift.Type) -> int:
	return stats.get_frail(shift)

## The damage an attack dealing `amount` does to this card in `shift`
## (CreatureStats.get_hit_damage()).
func get_hit_damage(amount: int, shift: Shift.Type, pierce := 0) -> int:
	return stats.get_hit_damage(amount, shift, pierce)

## Adds `amount` to damage_taken.
func take_damage(amount: int) -> void:
	stats.take_damage(amount)

## Removes all damage taken.
func heal() -> void:
	stats.heal()

# --- Modifiers ---

# Every modifier primitive below also takes a Thorns, an OnHit, a Piercing
# or a status (Poison, Brittle, Frail): it changes the card's armor
# (get_armor()), thorns (get_thorns()), on-hit effects (get_on_hit()), pierce
# (get_pierce()) or statuses for the given shift instead of its stat.

## Adds a modifier that applies in both shifts until it is removed.
func add_modifier(modifier: StatModifier) -> void:
	for shift : Shift.Type in Shift.Type.values():
		add_stat_modifier(modifier, shift)

## Adds a modifier that only counts towards the given shift's stat, and,
## unlike add_shift_modifier(), lasts until it is removed.
func add_stat_modifier(modifier: StatModifier, shift: Shift.Type) -> void:
	stats.add_effect(modifier, shift)

## Adds a modifier that counts towards `stat`'s stat and is removed when this
## card leaves `scope`, the shift it was given in. Call it once per stat for
## a modifier that counts towards both.
func add_shift_modifier(modifier: StatModifier, stat: Shift.Type, scope: Shift.Type) -> void:
	stats.add_scoped_effect(modifier, stat, scope)

func remove_modifier(modifier: StatModifier) -> void:
	stats.remove_effect(modifier)

## Removes every modifier (armor, thorns, on-hit effects, pierce and statuses
## included).
func clear_effects() -> void:
	stats.clear_effects()

# --- Attack effects ---

## How much of the defender's armor this card's attacks in `shift` ignore
## (CreatureStats.get_pierce()).
func get_pierce(shift: Shift.Type) -> int:
	return stats.get_pierce(shift)

## The on-hit effects this card's attacks in `shift` give the defender
## (CreatureStats.get_on_hit()).
func get_on_hit(shift: Shift.Type) -> Array[OnHit]:
	return stats.get_on_hit(shift)

## The stacks of `status` each hit of this card's attacks in `shift` gives
## the defender (CreatureStats.get_on_hit_amount()). The card face and the
## combat log show it.
func get_on_hit_amount(status: OnHit.Status, shift: Shift.Type) -> int:
	return stats.get_on_hit_amount(status, shift)

## Gives this card the status of one hit by an attacker with `on_hit` landed
## in `shift` (CreatureStats.add_status()).
func add_status(on_hit: OnHit, shift: Shift.Type) -> void:
	stats.add_status(on_hit, shift)

# --- Abilities ---

## Returns the card's ability for the given shift, or null if it has none.
func get_ability(shift: Shift.Type) -> Ability:
	return data.get_ability(shift) if data != null else null

## Switches the card to the given shift: removes the modifiers and
## piercings scoped to every other shift, then triggers this shift's ability
## (CardTrigger.trigger(): an INSTANCE then resolves, discarded or, with
## stays_when_resolved, used up). Does nothing if the card is face down (see
## revealed), or if it can't trigger for it (CardTrigger.can_trigger(): it is
## already in this shift, resolving or used up). Returns true if an ability
## triggered and acted (Ability.would_act()).
func apply_shift(shift: Shift.Type) -> bool:
	if not revealed or not _trigger.can_trigger(shift):
		return false
	stats.clear_scopes_except(shift)
	return _trigger.trigger(shift)

## Applies the shift token's current shift (apply_shift()). Does nothing if
## there is no shift token.
func apply_current_shift() -> void:
	var token := ShiftToken.get_shift_token()
	if token != null:
		apply_shift(token.shift_type)

## Runs `reaction` each time this card's play area's row changes
## (on_row_changed()), until the next shift is applied to the card or it
## leaves play. An ability calls it while it triggers, with a reaction that
## holds what this trigger has done (Ability._affect_targets()); the card
## doesn't know what it does.
func react_to_row(reaction: Ability.RowReaction) -> void:
	_trigger.react_to_row(reaction)

## The row reactions of the ability triggered for the active shift
## (react_to_row()), for a combat forecast to preview (CombatForecast).
func get_row_reactions() -> Array[Ability.RowReaction]:
	return _trigger.get_row_reactions()

## Runs the reactions of the ability triggered for the active shift
## (react_to_row()) after a change in this card's play area's row; PlayArea
## calls it (CardTrigger.on_row_changed()).
func on_row_changed() -> void:
	_trigger.on_row_changed()

## True if the card's abilities were applied for a shift (apply_shift()) since
## it entered play.
func has_active_shift() -> bool:
	return _trigger.has_active_shift()

## True once the card has resolved and stayed in play (stays_when_resolved):
## it never triggers again.
func is_used_up() -> bool:
	return _trigger.is_used_up()

## True if this card's ability for `shift` won't trigger
## (CardTrigger.is_inactive_shift()). Its ability text and defense icons for
## that shift are dimmed, and its stat for it shows its armor (CardFace).
func is_inactive_shift(shift: Shift.Type) -> bool:
	return _trigger.is_inactive_shift(shift)

## True if the card, played now, goes on a creature: CardData.is_played_on_creature()
## for the shift token's current shift, or for DAY (the shift a game starts
## in) if there is no shift token.
func is_played_on_creature() -> bool:
	var token := ShiftToken.get_shift_token()
	return data.is_played_on_creature(token.shift_type if token != null else Shift.Type.DAY)

# --- Face ---

# Refreshes the whole face (CardFace.update_face()) when what the card looks
# like changes: face up or down, held back, or its icons. Does nothing before the card is
# ready (e.g. a copy being set up, create_copy()): _ready shows it.
func _update_face() -> void:
	if is_node_ready():
		_face.update_face()

## Refreshes the face's labels at the end of the frame
## (CardFace.queue_labels()) whenever a modifier, the damage, the shift or the
## attached cards change, once however many change in the frame. Does nothing
## before the card is ready, like _update_face().
func queue_labels() -> void:
	if is_node_ready():
		_face.queue_labels()

## Refreshes the face's labels now if a refresh is queued
## (CardFace.flush_labels()), for code that reads them right after a change
## (e.g. tests).
func flush_face() -> void:
	if is_node_ready():
		_face.flush_labels()

## Shows what a combat forecast expects for this card on its face
## (CardFace.show_forecast(), CardForecast), until clear_forecast().
func show_forecast(forecast: CardForecast) -> void:
	_face.show_forecast(forecast)

func clear_forecast() -> void:
	_face.clear_forecast()

## What the face's row for `shift` shows (CardFace.get_shown_icons()), for
## the card viewer to explain.
func get_shown_icons(shift: Shift.Type) -> Array[AbilityText.FaceIcon]:
	return _face.get_shown_icons(shift)

## True if the face shows the card's life (CardFace.shows_life()), for the
## card viewer to explain.
func shows_life() -> bool:
	return _face.shows_life()

# --- Highlight ---

## Flashes a glow in `shift`'s color around the card after `delay` seconds,
## to show that its ability triggered (CardHighlight.flash(); PlayArea cues
## the cards in the order they triggered). Nothing with animations off.
func cue_trigger(shift: Shift.Type, delay: float) -> void:
	_highlight.flash(Shift.COLORS[shift], delay)

## Removes both the borders and the glow.
func clear_highlight() -> void:
	highlight_shifts = []
	highlight_now = false
