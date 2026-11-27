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
## creature played next to a neighbour buff (Card.react_to_row(),
## RowReaction). Each creature is affected once per trigger, however often
## the row changes, and keeps the effect for the rest of the shift even if
## it leaves reach. An INSTANCE resolves at once, so only the row it is
## played into counts.
func _affect_targets(card: Card, shift: Shift.Type) -> void:
	var reaction := RowReaction.new(self, card, shift)
	reaction.run()
	if card.data.is_persistent():
		card.react_to_row(reaction)

## Gives `target` this ability's effect from `card`, triggered in `shift`, for
## _affect_targets(): give_effects() on its stats, then, from a persistent
## card, its effects on another creature go when `card` leaves play
## (_remove_when_leaves()).
func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	give_effects(card, target.stats, shift)
	_remove_when_leaves(card, target)

## Gives `target`, a creature's stats, this ability's effect from `card`,
## triggered in `shift` (_give_effects()), and notes `card` as the source of
## each effect on another creature from a persistent card, which goes when
## `card` leaves play (CreatureStats.set_effect_source()). `target` is the
## creature's own stats (_affect()) or a copy, for a combat forecast
## (CombatForecast, RowReaction.preview()), which must change nothing else:
## logging, signals and lifetimes stay in _affect(). `creatures` is the
## number of player creatures to count Pack amounts with
## (StatModifierAbility), or -1 to count the ones in play now. Returns the
## effects given.
func give_effects(card: Card, target: CreatureStats, shift: Shift.Type,
		creatures := -1) -> Array[RefCounted]:
	var given := _give_effects(card, target, shift, creatures)
	for effect in given:
		if card.data.is_persistent() and target != card.stats:
			target.set_effect_source(effect, card)
	return given

## Gives `target` (a creature's stats) this ability's effects, for
## give_effects(), and returns the effects given. Abilities that affect
## creatures override it; gives nothing by default.
func _give_effects(_card: Card, _target: CreatureStats, _shift: Shift.Type,
		_creatures: int) -> Array[RefCounted]:
	return []

## From a persistent `card`, removes the effects it gave `target`
## (CreatureStats.remove_effects_from()) when `card` leaves play. A card
## leaving play drops its own effects, so only other creatures need it.
static func _remove_when_leaves(card: Card, target: Card) -> void:
	if target == card or not card.data.is_persistent():
		return
	_on_card_leaves(card, target, func(current: Card) -> void: current.stats.remove_effects_from(card))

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

## Gives `target` (a creature's stats) `effect` (a Piercing) for `shift`,
## for as long as `card`'s type lasts (CardData.is_persistent()): for good
## from an INSTANCE, otherwise for that shift and while `card` stays in play
## (give_effects()). Returns it, for _give_effects().
static func _give_effect(card: Card, target: CreatureStats, effect: RefCounted,
		shift: Shift.Type) -> Array[RefCounted]:
	if card.data.is_persistent():
		target.add_scoped_effect(effect, shift, shift)
	else:
		target.add_effect(effect, shift)
	return [effect]

# --- Description ---

## Returns the short rules text shown on the card, e.g. "Draw 1 card", for
## this ability on `card` in its `shift` slot (some effects depend on both).
## It must fit on one line next to a stat, so it may use AbilityText's icon
## tokens (e.g. "{left} +1 {day}") and keywords; get_explanation() spells a
## keyword out, or AbilityText.KEYWORDS explains it below that.
@abstract func get_description(card: CardData, shift: Shift.Type) -> String

## The description `card`'s face shows for this ability in its `shift` slot:
## get_description() by default. An ability whose amount is counted from a
## zone (get_counted_zone()) shows the amount it gives now instead, or for
## Pack, with `creatures` player creatures when that isn't -1 (a combat
## forecast's count, CardForecast).
func get_face_description(card: Card, shift: Shift.Type, _creatures := -1) -> String:
	return get_description(card.data, shift)

## The zone whose cards this ability counts, or null if it counts none. The
## face of a card with this ability refreshes each time a card enters or
## leaves it (CardFace), since that changes get_face_description().
func get_counted_zone() -> CardZone:
	return null

## Returns e.g. "1 card" or "2 cards", for descriptions.
static func count_text(count: int, noun: String) -> String:
	return "%d %s%s" % [count, noun, "" if count == 1 else "s"]

## A sentence saying in plain words what this ability does on `card` in its
## `shift` slot, for the card viewer (AbilityText.get_explanation()), e.g.
## "Discards the top 3 cards of your deck." with the real amounts. It spells
## out every keyword of its description but those AbilityText.KEYWORDS
## explains below it (what a stat is, thorns and the on-hit statuses). It
## may use AbilityText's tokens.
@abstract func get_explanation(card: CardData, shift: Shift.Type) -> String

## The creatures this ability changes, for explanations (get_explanation()):
## the creature it acts from (get_anchor_text()). The neighbour abilities
## name theirs (Adjacency.get_targets_text()).
func _get_targets_text(card: CardData, shift: Shift.Type) -> String:
	return get_anchor_text(card, shift, "itself")

## Names the creature `card`'s ability in `shift` acts from, for
## explanations: `own` ("itself", "it" or "its") for a card that acts from
## itself, "its creature" (or "its creature's" for "its") for a card played
## on a creature (CardData.is_played_on_creature()).
static func get_anchor_text(card: CardData, shift: Shift.Type, own: String) -> String:
	if not card.is_played_on_creature(shift):
		return own
	return "its creature's" if own == "its" else "its creature"

## How long an effect `card` gives in `shift` lasts, for explanations: "during
## the day" (or night) from a persistent card (CREATURE or MODIFIER), which gives
## it again each time that shift comes; from an INSTANCE "for good", or
## "every day from now on" for an effect that counts only in the shift it was
## given in (`shift_only`: thorns, on-hit statuses, pierce).
static func get_lasting_text(card: CardData, shift: Shift.Type, shift_only := false) -> String:
	var shift_name := "day" if shift == Shift.Type.DAY else "night"
	if card.is_persistent():
		return "during the " + shift_name
	return "every %s from now on" % shift_name if shift_only else "for good"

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

## What one trigger of an ability that affects creatures does when its
## card's row changes (_affect_targets(), Card.react_to_row()): it affects
## each creature that has come into reach (get_targets()), once. An object
## rather than a lambda, so a combat forecast can ask what it would do in a
## row the board doesn't have yet (preview()) without changing anything.
## The affected creatures are kept by instance id, here rather than in the
## ability, which is shared between cards.
class RowReaction extends RefCounted:
	## The shift the ability triggered in.
	var shift : Shift.Type
	var _ability : Ability
	var _card : Card
	var _affected : Array[int] = []

	func _init(ability: Ability, card: Card, p_shift: Shift.Type) -> void:
		_ability = ability
		_card = card
		shift = p_shift

	## Affects each creature in the card's row it hasn't affected yet
	## (Ability._affect()).
	func run() -> void:
		for target in get_new_targets(Ability.get_row(_card.get_ability_anchor()), []):
			_affected.append(target.get_instance_id())
			_ability._affect(_card, target, shift)

	## The creatures of `row` (left to right) this reaction would affect now:
	## those in reach of the card's anchor (Card.get_ability_anchor()) that it
	## hasn't affected, nor any whose instance id is in `also_affected`.
	func get_new_targets(row: Array[Card], also_affected: Array[int]) -> Array[Card]:
		var targets : Array[Card] = []
		for target in _ability.get_targets(_card.get_ability_anchor(), row, shift):
			var id := target.get_instance_id()
			if not _affected.has(id) and not also_affected.has(id):
				targets.append(target)
		return targets

	## Gives the effect to the stats copies (`stats`) of the creatures this
	## reaction would affect in `row` (get_new_targets()), counting Pack
	## amounts with `creatures` (Ability.give_effects()), for a forecast
	## (CombatForecast). Only creatures with a copy in `stats` are affected.
	## The reaction itself doesn't change: the creatures previewed are added
	## to `also_affected` instead, so a later preview skips them too.
	func preview(row: Array[Card], stats: Dictionary[Card, CreatureStats], creatures: int,
			also_affected: Array[int]) -> void:
		for target in get_new_targets(row, also_affected):
			if stats.has(target):
				also_affected.append(target.get_instance_id())
				_ability.give_effects(_card, stats[target], shift, creatures)

	## The card whose ability this is.
	func get_card() -> Card:
		return _card
