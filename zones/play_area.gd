## Cards in play are child Card nodes of this play area. Their child order is
## their left-to-right order: index 0 is the leftmost card. A card played on a
## creature (Card.is_played_on_creature()) is attached to it instead: it
## is a child of that Card, not part of the row. Clicking a face-up card
## shows it large with the cards attached to it (CardZone).
class_name PlayArea extends CardZone

## Horizontal gap between neighbouring cards while the row fits in the Panel.
## Cards overlap once the row is wider than the Panel.
@export var card_gap : float = 20.0

## The order in which the sides' cards in play react to a shift. It has to be
## fixed because both sides' abilities change the player's hand: with the
## monster first, its discards and hand size changes happen before the
## player's draws in the same shift, so a card the player draws isn't
## discarded straight away. It doesn't decide which side's ShiftAbility
## shifts: two shift cards reacting to the same shift shift the same way.
const SHIFT_ORDER : Array[Side.Type] = [Side.Type.MONSTER, Side.Type.PLAYER]

# --- Lifecycle ---

func _ready() -> void:
	EventBus.turn_started.connect(_on_turn_started.unbind(1))
	# One static connection for every play area, not one per area or per
	# card: the order signal listeners are called in is the order they
	# connected, which would make the side that reacts first depend on when
	# its cards entered play.
	if not EventBus.shifted.is_connected(_apply_shift_to_all):
		EventBus.shifted.connect(_apply_shift_to_all)
	child_order_changed.connect(_on_row_changed)

# Every card that survived the last turn's combat is fully healed when the
# next turn starts.
func _on_turn_started() -> void:
	for card in get_cards():
		card.heal()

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
		if card.revealed and card.data != null and card.data.has_stats():
			creatures.append(card)
	return creatures

## True if any card here is face down (not yet revealed).
func has_face_down_card() -> bool:
	return get_cards().any(func(card: Card) -> bool: return not card.revealed)

## Moves the leftmost face-down card to where it goes once revealed, and
## returns it, still face down: a MODIFIER or INSTANCE is attached to the
## leftmost creature (for the monster, its starting card). Setting its
## `revealed` then triggers its ability for the current shift (Combat shows it
## first). Returns null if every card is face up.
func place_next_reveal() -> Card:
	for card in get_cards():
		if not card.revealed:
			var creatures := get_creatures()
			# Every non-creature, unlike Card.is_played_on_creature(): the monster
			# applies all its revealed cards to its starting card.
			if not card.data.has_stats() and not creatures.is_empty():
				card.reparent(creatures[0], false)
			return card
	return null

## Applies `shift` (Card.apply_shift()) to every card in play: each play area
## in SHIFT_ORDER, its cards left to right, each creature before the cards
## attached to it. A card that leaves play while an earlier one triggers is
## skipped.
static func _apply_shift_to_all(shift: Shift.Type) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var cards : Array[Card] = []
	for _side in SHIFT_ORDER:
		for node in tree.get_nodes_in_group(SideNode.GROUP):
			var area := node as PlayArea
			if area != null and area.side == _side:
				for card in area.get_cards():
					cards.append(card)
					cards.append_array(card.get_attached_cards())
	for card in cards:
		if is_instance_valid(card) and card.is_in_play():
			card.apply_shift(shift)

# Abilities that depend on the row (FlankedProtectAbility) react to the new
# row (Card.on_row_changed()), every card left to right and each creature
# before its attached cards, and every card's labels are refreshed: its
# shield for the shift ahead can depend on its neighbours. One pass is
# enough: an effect a later card gives an earlier one refreshes that card's
# labels itself (Card.add_effect() etc.). Not while the area is leaving the
# tree, when its cards' faces may already be gone.
func _on_row_changed() -> void:
	if not is_inside_tree():
		return
	for card in get_cards():
		if not card.is_inside_tree():
			continue
		if card.is_in_play():
			for source : Card in [card] + card.get_attached_cards():
				source.on_row_changed()
		card.update_labels()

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

## Moves `card` into play at the right end of the row, wherever over the area
## it was dropped, emits EventBus.card_played, then triggers the card's
## ability for the current shift. Game rule: a new creature always goes right
## of the creatures already in play, so the player can't slot one between
## neighbours. A card played on a creature is
## attached to the creature at `global_point` instead (check can_play() first;
## without a creature there it is an error and nothing happens). An INSTANCE
## resolves right away and is discarded. The card is placed at once, but is
## drawn flying there from where it was and landing (Card.land_from()); a
## discarded INSTANCE lands before it flies to the pile.
func play_card(card: Card, global_point: Vector2) -> void:
	var anchor := _anchor_at(card, global_point)
	if anchor == null:
		push_error("PlayArea: %s must be played on a creature." % card.data.resource_path)
		return
	var from := card.global_position
	if anchor != card:
		# The creature places it (Card._layout_attached()).
		card.reparent(anchor, false)
	else:
		# Not keeping the global transform: the old parent's scale and
		# rotation would come along. The card stays where it was dropped until
		# the layout places it, so an INSTANCE that resolves right away is
		# discarded from there.
		var dropped_at := card.global_position
		card.reparent(self, false)
		card.global_position = dropped_at
	# Before its ability triggers, which discards an INSTANCE.
	card.land_from(from)
	_on_played(card)

## Creates a card from `data` (e.g. just drawn from a deck) and plays it at the
## right end of the row, like play_card(), and returns it. A card played face
## down (`revealed` false) doesn't trigger until it is revealed
## (Card.revealed). A revealed INSTANCE has already resolved and been
## discarded when this returns.
func play_new_card(data: CardData, revealed: bool) -> Card:
	var card := Card.create(data)
	card.revealed = revealed
	add_child(card)
	_on_played(card)
	return card

# Emits EventBus.card_played for `card`, which was just put in play, then
# triggers its ability for the current shift.
func _on_played(card: Card) -> void:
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
	# A creature joins the row at its right end (play_card()); any other card
	# played into the row (e.g. an INSTANCE that draws) isn't one of the
	# creatures abilities look at.
	if anchor == card and card.data.has_stats():
		row.append(card)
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

## Clears the highlight of every card in play here.
func clear_highlights() -> void:
	for card in get_cards():
		card.clear_highlight()

# --- Layout ---

## The middle of the area cards are laid out in, in global coordinates.
func get_global_center() -> Vector2:
	return _panel.get_global_rect().get_center()

## True if `global_point` (e.g. the mouse position) is over this play area.
func has_point(global_point: Vector2) -> bool:
	return _panel.get_global_rect().has_point(global_point)

# Places the cards in one row centred in the Panel, in child order.
func _layout_cards() -> void:
	var cards := get_cards()
	if cards.is_empty():
		return
	var area := _panel.size
	var card_size := cards[0].size
	var spacing := _fit_spacing(card_size.x + card_gap, card_size.x, cards.size())
	var row_width := card_size.x + spacing * (cards.size() - 1)
	var left := (area.x - row_width) / 2.0
	for i in cards.size():
		cards[i].position = Vector2(left + i * spacing, (area.y - card_size.y) / 2.0)
