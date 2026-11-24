@abstract
class_name Ability extends Resource

# --- Triggering ---

## Runs the ability for `card`. `shift` is the shift it was triggered in, so
## effects that only last for that shift can be scoped to it.
@abstract func trigger_ability(card: Card, shift: Shift.Type) -> void

## False if triggering the ability for `card` in `shift` right now would do
## nothing, e.g. a ShiftAbility after another card has already shifted. Asked
## just before it triggers (Card.apply_shift()), so its card isn't shown
## triggering (PlayArea's trigger cue). True by default.
func would_act(_card: Card, _shift: Shift.Type) -> bool:
	return true

## Gives each of get_targets() this ability's effect (_affect()). An ability
## that changes creatures in play calls it from trigger_ability(), so that
## every such ability treats the row alike: from a persistent card (CREATURE
## or MODIFIER) it keeps acting for the rest of the shift, and each time the
## row changes it affects the creatures that have come into reach, e.g. a
## creature played next to a neighbour buff (Card.react_to_row()). Each
## creature is affected once per trigger, however often the row changes, and
## keeps the effect for the rest of the shift even if it leaves reach. An
## INSTANCE resolves at once, so only the row it is played into counts.
## The affected cards are kept by instance id in the callable, not in the
## ability, which is shared between cards (see _on_card_leaves()).
func _affect_targets(card: Card, shift: Shift.Type) -> void:
	var affected : Array[int] = []
	var affect_new := func() -> void:
		var anchor := card.get_ability_anchor()
		for target in get_targets(anchor, get_row(anchor), shift):
			if not affected.has(target.get_instance_id()):
				affected.append(target.get_instance_id())
				_affect(card, target, shift)
	affect_new.call()
	if card.data.is_persistent():
		card.react_to_row(affect_new)

## Gives `target` this ability's effect from `card`, triggered in `shift`, for
## _affect_targets(). Abilities that use it override this; does nothing by
## default.
func _affect(_card: Card, _target: Card, _shift: Shift.Type) -> void:
	pass

## Calls `action` with `target` when `card` leaves play, unless `target` has
## been freed by then. Returns the callable that does it, so it can also be
## connected to other signals (e.g. EventBus.shifted). Running it twice calls
## `action` twice, so `action` must be harmless to repeat.
## Ability resources are shared between cards, so the signal connection holds
## the per-card state. A lambda is used instead of bind(): callables that
## differ only in their bound arguments count as the same connection, so a
## second trigger on the same target (e.g. in the next shift) would fail to
## connect. `target` is held as a WeakRef because Godot logs an error when a
## lambda runs after one of its captured objects was freed.
static func _on_card_leaves(card: Card, target: Object, action: Callable) -> Callable:
	var target_ref : WeakRef = weakref(target)
	var run := func() -> void:
		var current : Object = target_ref.get_ref()
		if current != null:
			action.call(current)
	card.tree_exiting.connect(run, CONNECT_ONE_SHOT)
	return run

## Gives `target` a new `effect` (a Piercing) for `shift`,
## for as long as `card`'s type lasts (CardData.is_persistent()): for good
## from an INSTANCE, otherwise for that shift and while `card` stays in play.
static func _give_effect(card: Card, target: Card, effect: RefCounted, shift: Shift.Type) -> void:
	if not card.data.is_persistent():
		target.add_effect(effect, shift)
		return
	target.add_shift_effect(effect, shift)
	# A card leaving play drops its own effects.
	if target != card:
		_on_card_leaves(card, target, func(current: Card) -> void: current.remove_effect(effect))

# --- Description ---

## Returns the short rules text shown on the card, e.g. "Draw 1 card", for
## this ability on `card` in its `shift` slot (some effects depend on both).
## It must fit on one line next to a stat, so it may use AbilityText's icon
## tokens (e.g. "{left} +1 {day}") and keywords; a new keyword also needs its
## entry in AbilityText.KEYWORDS.
@abstract func get_description(card: CardData, shift: Shift.Type) -> String

## The description `card`'s face shows for this ability in its `shift` slot:
## get_description() by default. An ability whose amount is counted from a
## zone (get_counted_zone()) shows the amount it gives now instead.
func get_face_description(card: Card, shift: Shift.Type) -> String:
	return get_description(card.data, shift)

## The zone whose cards this ability counts, or null if it counts none. The
## face of a card with this ability refreshes each time a card enters or
## leaves it (CardFace), since that changes get_face_description().
func get_counted_zone() -> CardZone:
	return null

## Returns e.g. "1 card" or "2 cards", for descriptions.
static func count_text(count: int, noun: String) -> String:
	return "%d %s%s" % [count, noun, "" if count == 1 else "s"]

# --- Targets ---

## Returns the cards in play this ability affects when it triggers in `shift`
## from `anchor` (Card.get_ability_anchor(): the card itself, or the creature
## it is attached to), `anchor` included if it is affected. `row` is the face-up creatures of
## `anchor`'s play area in left-to-right order (PlayArea.get_creatures()),
## `anchor` included if it is a creature. It is passed in, not read from the
## play area, so the same rules can preview where a card that is still being
## dragged would land (see PlayArea.get_cards_affected_by()). Returns `anchor`
## by default: its own stat for StatModifierAbility, and the card itself (or
## the creature it goes on) for abilities whose effect is outside the play
## area (e.g. drawing), so dragging it still shows that it does something.
func get_targets(anchor: Card, _row: Array[Card], _shift: Shift.Type) -> Array[Card]:
	return [anchor]

## The row get_targets() is given when the ability triggers: the face-up
## creatures of `anchor`'s play area, left to right (PlayArea.get_creatures()),
## or just `anchor` if it isn't in a play area.
static func get_row(anchor: Card) -> Array[Card]:
	var play_area := anchor.get_play_area()
	if play_area == null:
		return [anchor]
	return play_area.get_creatures()

## False if a monster's card must never have this ability
## (MonsterData.is_valid_starting_card() and is_valid_deck_card() reject it),
## e.g. a player drawback that makes no sense on the monster's side. True by
## default.
func is_for_monsters() -> bool:
	return true

## True if this ability works against `side`, the side whose card has it: a
## drawback (the Drawback family, docs/balancing.md), e.g. a negative stat,
## or for the player mill, discard and kill, for the monster draw
## and a bigger hand. The simulator's players read it to play around
## drawbacks (tools/simulator/sim_player.gd), so a new drawback ability
## overrides it. False by default.
func is_drawback_for(_side: Side.Type) -> bool:
	return false

## True if the ability changes creatures in play (e.g. their stats). An
## INSTANCE played in this ability's shift must be played on a creature
## (CardData.is_played_on_creature()).
func affects_creatures() -> bool:
	return false

## True if the cards get_targets() returns are the creatures the ability acts
## on, rather than just its own card, shown to say it does something (e.g.
## drawing). Lets the simulator weigh where a drawback lands
## (tools/simulator/sim_player.gd). affects_creatures() by default; an
## ability that acts on creatures without needing to be played on one (e.g.
## killing) overrides it.
func acts_on_creatures() -> bool:
	return affects_creatures()
