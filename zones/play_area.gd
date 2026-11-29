## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card. The player plays a
## creature into any slot of the row (play_card()); while one is dragged over
## the area the row opens a gap where it would go (show_drop_gap()). A card
## played on a
## creature (Card.is_played_on_creature()) is attached to it instead: it
## is a child of that Card, not part of the row. A face-up card
## right-clicked or long-pressed is shown large with the cards attached to it
## (CardZone).
## In their turn, the player holds one of their creatures back from attacking
## (Card.held_back, Combat.get_attackers()), or lets it attack again, by
## clicking (on a phone, tapping) it: a card attached to a creature stands
## for it. A creature held back sits HELD_BACK_OFFSET lower than the row,
## away from the monster (_layout_cards()), with a badge on its face
## (CardFace). Holding lasts until the player lets it go or the creature
## leaves play.
class_name PlayArea extends CardZone

## Horizontal gap between neighbouring cards while the row fits in the Panel.
## Cards overlap once the row is wider than the Panel.
@export var card_gap : float = 23.0
## Seconds the row takes to slide open where a dragged creature would go, or
## to close again (show_drop_gap()).
@export var gap_slide_duration : float = 0.15

## The order in which the sides' cards in play react to a shift, each side's
## left to right: the player's first, so where the player places a card
## decides when it triggers, ahead of every monster card. It has to be fixed
## because both sides' abilities change the player's hand and deck: the
## player's draws come before the monster's discards and mills in the same
## shift, so a card drawn then can be discarded straight away (only when the
## hand held fewer cards than the discard), and the cards drawn are milled
## from no more. It doesn't decide which side's ShiftAbility shifts: two
## shift cards reacting to the same shift shift the same way.
const SHIFT_ORDER : Array[Side.Type] = [Side.Type.PLAYER, Side.Type.MONSTER]
## Seconds between the flashes of two cards that triggered one after the
## other on a shift (_cue_triggers()), so the player sees the order.
const TRIGGER_CUE_STAGGER := 0.15
## How much lower than the row a creature held back sits: down, away from
## the monster's row above, as if stepping back from the fight.
const HELD_BACK_OFFSET := 40.0

# The time (Time.get_ticks_msec(), in seconds) the last trigger cue has
# faded by: the cues of a shift that follows straight away (a ShiftAbility's)
# wait for it (_cue_triggers()).
static var _cues_end := 0.0

# The row index a dragged creature would be played at, which the layout
# leaves a free slot for, or -1 for none (show_drop_gap()).
var _gap_index := -1
# True while the next layout is for the gap opening, moving or closing: it
# slides the cards there instead of placing them at once.
var _slide_next_layout := false
# True while a change to the row waits for its cards to react to it
# (_on_child_order_changed(), react_to_row_change()).
var _row_changed := false

# --- Lifecycle ---

func _ready() -> void:
	# One static connection for every play area, not one per area or per
	# card: the order signal listeners are called in is the order they
	# connected, which would make the side that reacts first depend on when
	# its cards entered play.
	if not EventBus.shifted.is_connected(_apply_shift_to_all):
		EventBus.shifted.connect(_apply_shift_to_all)
	child_order_changed.connect(_on_child_order_changed)

# --- Lookup ---

## Returns the play area for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> PlayArea:
	return SideNode.find(PlayArea, p_side) as PlayArea

# --- Cards in play ---

## Returns the face-up CREATURE cards in play here, left to right: the cards
## that attack and are attacked in combat.
func get_creatures() -> Array[Card]:
	var creatures : Array[Card] = []
	for card in get_cards():
		if _is_creature(card):
			creatures.append(card)
	return creatures

# True if `card` is a face-up CREATURE (get_creatures()).
static func _is_creature(card: Card) -> bool:
	return card.revealed and card.data != null and card.data.has_stats()

## True if any card here is face down (not yet revealed).
func has_face_down_card() -> bool:
	return get_cards().any(func(card: Card) -> bool: return not card.revealed)

## Returns the leftmost face-down card, still face down, or null if every card
## is face up. It is revealed where it is: setting its `revealed` triggers its
## ability for the current shift (Combat shows it first). A revealed MODIFIER
## stays in its place in the row and acts from the row's first creature (for
## the monster, its starting card; Card.get_ability_anchor()); a revealed
## INSTANCE resolves the same way, then is discarded, or stays used up if
## the card stays when resolved (Card.stays_when_resolved, as the monster's
## cards do).
func get_next_reveal() -> Card:
	for card in get_cards():
		if not card.revealed:
			return card
	return null

## Every card in play in the order they react to a shift: each play area in
## SHIFT_ORDER, its cards left to right, each creature before the cards
## attached to it.
static func get_cards_in_shift_order() -> Array[Card]:
	var tree := Engine.get_main_loop() as SceneTree
	var cards : Array[Card] = []
	for _side in SHIFT_ORDER:
		for node in tree.get_nodes_in_group(SideNode.GROUP):
			var area := node as PlayArea
			if area != null and area.side == _side:
				for card in area.get_cards():
					cards.append(card)
					cards.append_array(card.get_attached_cards())
	return cards

## Applies `shift` (Card.apply_shift()) to every card in play, in
## get_cards_in_shift_order(), then shows the ones whose ability triggered in
## that order (_cue_triggers()). A card that leaves play while an earlier one
## triggers is skipped.
static func _apply_shift_to_all(shift: Shift.Type) -> void:
	var triggered : Array[Card] = []
	for card in get_cards_in_shift_order():
		if is_instance_valid(card) and card.is_in_play() and card.apply_shift(shift):
			triggered.append(card)
	_cue_triggers(triggered, shift)

# Godot emits child_order_changed while it is still adding, moving or
# removing the child, when no child of this area may be added or removed. A
# reaction may kill a card, which removes it, so the
# reactions wait until the change is done: the code that changed the row runs
# them right after (react_to_row_change()), and any other change, such as a
# card added directly, gets them at the end of the frame.
func _on_child_order_changed() -> void:
	if _row_changed:
		return
	_row_changed = true
	react_to_row_change.call_deferred()

## Abilities that affect creatures react to a row change that is waiting
## (_on_child_order_changed(); Card.on_row_changed(),
## Ability._affect_targets()), every card left to right and each creature
## before its attached cards. One pass is enough: an effect a later card
## gives an earlier one refreshes that card's labels itself
## (Card.add_stat_modifier() etc.). Call it right after a change to
## the row; it does nothing if no change is waiting. A reaction that kills a
## card runs the reactions to that removal first (Card.discard()), which the
## rest of this pass then skips the removed card for. Not while the area is
## leaving the tree, when its cards' faces may already be gone.
func react_to_row_change() -> void:
	if not _row_changed:
		return
	_row_changed = false
	if not is_inside_tree():
		return
	for card in get_cards():
		if not card.is_inside_tree():
			continue
		if card.is_in_play():
			for source : Card in [card] + card.get_attached_cards():
				source.on_row_changed()

## The face-up creature at `global_point`'s x position, or null if there is
## none. Where cards overlap, the one drawn on top (further right).
func get_creature_at(global_point: Vector2) -> Card:
	var creatures := get_creatures()
	creatures.reverse()
	for creature in creatures:
		var rect := creature.get_global_rect()
		if global_point.x >= rect.position.x and global_point.x <= rect.end.x:
			return creature
	return null

# --- Playing ---

## True if `card` can be played at `global_point`: the point is over this play
## area and, for a card played on a creature, over a creature
## (get_creature_at()).
func can_play(card: Card, global_point: Vector2) -> bool:
	return has_point(global_point) and _anchor_at(card, global_point) != null

## True if `card` can be played here somewhere: it isn't played on a creature,
## or there is a face-up creature to play it on.
func has_place_for(card: Card) -> bool:
	return not card.is_played_on_creature() or not get_creatures().is_empty()

## Moves `card` into the row at the slot under `global_point`
## (get_insert_index()): the player places a creature anywhere in the row,
## left of, between or right of the cards already in play. Then emits
## EventBus.card_played and triggers the card's ability for the current
## shift. A card played on a creature is attached to the creature at
## `global_point` instead (check can_play() first; without a creature there it
## is an error and nothing happens). An INSTANCE resolves right away and is
## discarded. The card is placed at once, but is drawn flying there from where
## it was and landing (Card.land_from()); a discarded INSTANCE lands before it
## flies to the pile.
func play_card(card: Card, global_point: Vector2) -> void:
	var anchor := _anchor_at(card, global_point)
	if anchor == null:
		push_error("PlayArea: %s must be played on a creature." % card.data.resource_path)
		return
	var from := card.global_position
	if anchor != card:
		# The creature places it (CardStack.layout()).
		card.reparent(anchor, false)
	else:
		# Not keeping the global transform: the old parent's scale and
		# rotation would come along. The card stays where it was dropped until
		# the layout places it, so an INSTANCE that resolves right away is
		# discarded from there.
		var dropped_at := card.global_position
		# Before it joins, so it doesn't count itself. A child index, not a
		# row index: the Panel is a child too.
		var row := get_cards()
		var index := get_insert_index(global_point)
		card.reparent(self, false)
		if index < row.size():
			move_child(card, row[index].get_index())
		card.global_position = dropped_at
		react_to_row_change()
	# Before its ability triggers, which discards an INSTANCE.
	card.land_from(from)
	_on_played(card)

## Creates a card from `data` (e.g. the monster's deck) and plays it at the
## right end of the row, like play_card(), and returns it. A card played face
## down (`revealed` false) doesn't trigger until it is revealed
## (Card.revealed). A revealed INSTANCE has already resolved and been
## discarded when this returns.
func play_new_card(data: CardData, revealed: bool) -> Card:
	var card := Card.create(data)
	card.revealed = revealed
	add_child(card)
	react_to_row_change()
	_on_played(card)
	return card

# Logs `card`, which was just put in play, and where it went
# (EventBus.logged), emits EventBus.card_played for it, then triggers its
# ability for the current shift.
func _on_played(card: Card) -> void:
	# The drop closed the gap (clear_highlights()), but the row isn't slid
	# shut: the card fills it, and its flight (Card.land_from()) already
	# draws it moving into place.
	_slide_next_layout = false
	EventBus.logged.emit("%s plays %s" % [CombatLog.side_name(side), CombatLog.name_of(card)])
	EventBus.card_played.emit(side, card.data)
	# Last, because an INSTANCE is freed once it resolves.
	card.apply_current_shift()

# The card `card`'s abilities would act from if it were played at
# `global_point` (Card.get_ability_anchor()): the creature there for a card
# played on a creature (null if there is none), otherwise `card` itself,
# which goes into the row.
func _anchor_at(card: Card, global_point: Vector2) -> Card:
	if card.is_played_on_creature():
		return get_creature_at(global_point)
	return card

## The row index a card played into the row at `global_point` goes to: the
## number of cards in the row whose middle is left of the point. So dropping a
## card over the left half of a card in play puts it left of that card, and
## over its right half right of it.
func get_insert_index(global_point: Vector2) -> int:
	return _count_left_of(get_cards(), global_point)

## A point over this area where a card played into the row goes to row index
## `index` (get_insert_index()), clamped to the row: between the middles of the
## cards either side of that slot, or half way to the outer edge of the end
## card at either end. The middle of the area if the row is empty. Used by the
## simulation and the game driver to pick a slot.
func get_drop_point(index: int) -> Vector2:
	var cards := get_cards()
	var y := get_global_center().y
	if cards.is_empty():
		return get_global_center()
	index = clampi(index, 0, cards.size())
	if index == 0:
		var first := cards[0].get_global_rect()
		return Vector2((first.position.x + first.get_center().x) / 2.0, y)
	var before := cards[index - 1].get_global_rect()
	if index == cards.size():
		return Vector2((before.get_center().x + before.end.x) / 2.0, y)
	var after := cards[index].get_global_rect()
	return Vector2((before.get_center().x + after.get_center().x) / 2.0, y)

# How many of `cards` (left to right) have their middle left of
# `global_point`: the index a card dropped there takes among them.
static func _count_left_of(cards: Array[Card], global_point: Vector2) -> int:
	var count := 0
	for card in cards:
		if card.get_global_rect().get_center().x < global_point.x:
			count += 1
	return count

# --- Holding back ---

## True if the player can hold `creature` back or let it attack again now:
## it is one of this area's face-up creatures, this is the player's area, and
## it is the player's turn and that turn isn't ending (without a
## TurnManager, as in tests, any time), and holding back isn't locked
## (PlayerActions).
func can_hold_back(creature: Card) -> bool:
	if side != Side.Type.PLAYER or not get_creatures().has(creature) \
			or not PlayerActions.allows(PlayerActions.Action.HOLD_BACK):
		return false
	var turn_manager := TurnManager.get_turn_manager()
	return turn_manager == null or turn_manager.can_end_turn(Side.Type.PLAYER)

## Holds `creature` back from attacking, or with `held` false lets it attack
## again (Card.held_back; see the class comment), logs it and announces it
## (EventBus.hold_changed). The one way to change it, for the player's input
## and the simulator alike. Does nothing unless can_hold_back(), or if it is
## already so.
func set_held_back(creature: Card, held: bool) -> void:
	if creature.held_back == held or not can_hold_back(creature):
		return
	creature.held_back = held
	EventBus.logged.emit("%s %s" % [CombatLog.name_of(creature),
			"is held back" if held else "will attack again"])
	_slide_next_layout = true
	_queue_layout()
	EventBus.hold_changed.emit(side, creature.data)

# A click on `card` toggles holding back the creature it is, or is attached
# to, if the player can (can_hold_back()).
func _on_card_clicked(card: Card) -> void:
	var creature := card.get_host() if card.get_host() != null else card
	if can_hold_back(creature):
		set_held_back(creature, not creature.held_back)

# --- Highlight ---

## Returns the cards that `card`'s ability for `shift` would affect if `card`
## were played at `global_point`: cards in play, and `card` itself if it is
## affected (see Ability.get_targets()). A card played on a creature acts from
## the creature at `global_point`. Empty if the card has no ability in that
## shift, or can't be played there.
func get_cards_affected_by(card: Card, global_point: Vector2, shift: Shift.Type) -> Array[Card]:
	var ability := card.get_ability(shift)
	if ability == null:
		return []
	var anchor := _anchor_at(card, global_point)
	if anchor == null:
		return []
	var row := get_creatures()
	# A creature joins the row at the slot under the point (play_card()); any
	# other card played into the row (e.g. an INSTANCE that draws) isn't one
	# of the creatures abilities look at.
	if anchor == card and card.data.has_stats():
		row.insert(_count_left_of(row, global_point), card)
	return ability.get_targets(anchor, row, shift)

## Highlights the cards that `card`'s day and night abilities would affect if
## it were played at `global_point`, `card` itself included
## (Card.highlight_shifts), and marks those its ability for the current shift
## affects, which happens as soon as it is dropped (Card.highlight_now). Used
## while `card` is dragged over this play area.
func highlight_targets_of(card: Card, global_point: Vector2) -> void:
	var token := ShiftToken.get_shift_token()
	var targets_by_shift : Dictionary[Shift.Type, Array] = {}
	for shift : Shift.Type in Shift.Type.values():
		targets_by_shift[shift] = get_cards_affected_by(card, global_point, shift)
	var cards := get_cards()
	cards.append(card)
	for highlighted in cards:
		var shifts : Array[Shift.Type] = []
		for shift : Shift.Type in Shift.Type.values():
			if targets_by_shift[shift].has(highlighted):
				shifts.append(shift)
		highlighted.highlight_shifts = shifts
		highlighted.highlight_now = token != null and shifts.has(token.shift_type)

## Clears the highlight of every card in play here, and closes the gap left
## for a dragged creature (show_drop_gap()).
func clear_highlights() -> void:
	for card in get_cards():
		card.clear_highlight()
	_set_gap_index(-1)

# --- Trigger cues ---

# Flashes `cards`, whose abilities just triggered for `shift` in this order,
# one after the other TRIGGER_CUE_STAGGER apart (Card.cue_trigger()), so the
# player sees which fired first. A card that left play while triggering (an
# INSTANCE that resolved) isn't flashed. Only shows what already happened:
# the abilities have all triggered by now. Cues for the next shift start once
# these have faded (_cues_end), so a shift card's chained shift is shown
# after the shift it came from.
static func _cue_triggers(cards: Array[Card], shift: Shift.Type) -> void:
	if not Animations.enabled:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var delay := maxf(_cues_end - now, 0.0)
	var cued := 0
	for card in cards:
		if is_instance_valid(card) and card.is_in_play():
			card.cue_trigger(shift, delay + cued * TRIGGER_CUE_STAGGER)
			cued += 1
	if cued > 0:
		_cues_end = now + delay + (cued - 1) * TRIGGER_CUE_STAGGER + CardHighlight.FLASH_DURATION

# --- Layout ---

## The middle of the area cards are laid out in, in global coordinates.
func get_global_center() -> Vector2:
	return _panel.get_global_rect().get_center()

## True if `global_point` (e.g. the mouse position) is over this play area.
func has_point(global_point: Vector2) -> bool:
	return _panel.get_global_rect().has_point(global_point)

## Opens a free slot in the row where `card` would go if dropped at
## `global_point` (get_insert_index()), sliding the cards either side apart,
## so the player sees where it lands. Only for a creature, the only card that
## stays in the row; any other card closes the gap. clear_highlights() closes
## it too. Used while `card` is dragged over this play area.
func show_drop_gap(card: Card, global_point: Vector2) -> void:
	var goes_in_row := card.data.has_stats() and not card.is_played_on_creature()
	_set_gap_index(get_insert_index(global_point) if goes_in_row else -1)

# Lays the row out again with the free slot at `index` (-1 for none), sliding
# the cards there, if it moved.
func _set_gap_index(index: int) -> void:
	if index == _gap_index:
		return
	_gap_index = index
	_slide_next_layout = true
	_queue_layout()

# Places the cards in one row centred in the Panel, in child order, each
# centred vertically, with a free slot at _gap_index if there is one (a
# dragged creature's place, laid out as if it were already in the row).
# Cards may differ in size: a card is as wide as it is drawn (its size times
# its scale, e.g. the monster's larger starting card, Monster). Spaced as
# _get_spacings() says. Slides them there when the gap changed
# (_set_gap_index()), else places them at once: the simulation and the tests
# read the positions right after a layout.
func _layout_cards() -> void:
	var slide := _slide_next_layout and Animations.enabled
	_slide_next_layout = false
	var cards := get_cards()
	if cards.is_empty():
		return
	var gap := clampi(_gap_index, -1, cards.size())
	var widths : Array[float] = []
	var creatures : Array[bool] = []
	for card in cards:
		widths.append(card.size.x * card.scale.x)
		creatures.append(_is_creature(card))
	if gap >= 0:
		# A dragged creature is drawn at its plain size.
		widths.insert(gap, cards[0].size.x)
		creatures.insert(gap, true)
	var spacings := _get_spacings(widths, creatures)
	var row_width := 0.0
	for width : float in widths + spacings:
		row_width += width
	var x := (_panel.size.x - row_width) / 2.0
	var slot := 0
	for card in cards:
		if slot == gap:
			x += widths[slot] + spacings[slot]
			slot += 1
		var height := card.size.y * card.scale.y
		var y := (_panel.size.y - height) / 2.0 + (HELD_BACK_OFFSET if card.held_back else 0.0)
		_move_card(card, Vector2(x, y), slide)
		# The last slot has no spacing after it.
		x += widths[slot] + (spacings[slot] if slot < spacings.size() else 0.0)
		slot += 1

# The spacing after each slot of the row but the last, for slots `widths`
# wide, `creatures` telling which hold a face-up creature. card_gap while the
# row fits in the Panel. Otherwise only the gaps between two cards that
# aren't creatures shrink, below zero to overlap, so the row fits: a
# creature is never covered by its neighbours, so the monster's starting card
# stands clear of its deck's cards, which overlap each other instead. If
# every gap is beside a creature, they all shrink alike.
func _get_spacings(widths: Array[float], creatures: Array[bool]) -> Array[float]:
	var count := widths.size() - 1
	var spacings : Array[float] = []
	spacings.resize(maxi(count, 0))
	spacings.fill(card_gap)
	var room := _panel.size.x
	for width in widths:
		room -= width
	if count <= 0 or room >= card_gap * count:
		return spacings
	var squeezable : Array[int] = []
	for i in count:
		if not creatures[i] and not creatures[i + 1]:
			squeezable.append(i)
	if squeezable.is_empty():
		spacings.fill(room / count)
		return spacings
	var squeezed := (room - card_gap * (count - squeezable.size())) / squeezable.size()
	for i in squeezable:
		spacings[i] = squeezed
	return spacings

# Moves `card` to `target`, sliding it there over gap_slide_duration if
# `slide`, else at once. Either way stops the slide it was already in.
func _move_card(card: Card, target: Vector2, slide: bool) -> void:
	if not slide:
		_kill_tween(card)
		card.position = target
		return
	_start_tween(card).tween_property(card, "position", target, gap_slide_duration)
