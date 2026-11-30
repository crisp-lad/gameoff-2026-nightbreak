## Changes this card's own stat (or, for a card attached to a creature, the
## creature's) by `amount`. `stat` picks which stat(s) change: by default the
## stat of the shift it triggered in (both stats for an INSTANCE), or the day
## stat, the night stat or both, whichever shift it triggers in. A persistent
## card's (CREATURE or MODIFIER) change lasts for the shift it triggered in,
## even if it is to the other shift's stat: a day ability's +1 night stat is
## +1 armor during the day. An INSTANCE's change is permanent.
## Base of every stat-changing ability. Subclasses change which cards are
## affected by overriding get_targets() and how long the change lasts by
## overriding _add_modifier(); trigger_ability() itself stays shared. Like
## every ability that changes creatures, it also affects creatures that come
## into reach later in the shift (Ability._affect_targets()). The thorns
## abilities (ThornsAbility and its siblings) give thorns instead of a stat
## change by overriding only _create_modifier(): their descriptions name
## what the modifier changes (get_amount_text()). So do the pierce abilities
## (PierceAbility, GrowingPierceAbility), with a Piercing. The on-hit abilities (PoisonAbility, BrittleAbility,
## FrailAbility and their neighbour versions) give an OnHit the same way,
## and the life abilities (LifeAbility, AdjacentLifeAbility) a Life.
class_name StatModifierAbility extends Ability

## Which stat(s) of each target change. AUTO picks per ability: see
## _get_auto_stat(). AUTO is last so that the values saved in card files
## before it existed keep their meaning.
enum Stat { DAY, NIGHT, BOTH, AUTO }
## What `amount` is counted per (get_count()). NONE: once, a flat amount.
## HAND: per card in the player's hand. CREATURES: per player creature in
## play.
enum Count { NONE, HAND, CREATURES }

## The keyword a description names each Count with, before the amount
## (get_amount_text(), AbilityText.KEYWORDS).
const COUNT_KEYWORDS : Dictionary[Count, String] = {
	Count.NONE: "",
	Count.HAND: "Stash",
	Count.CREATURES: "Pack",
}
## How an explanation (get_explanation()) spells out each Count, after the
## amount: the meaning of its keyword.
const COUNT_EXPLANATIONS : Dictionary[Count, String] = {
	Count.NONE: "",
	Count.HAND: " for each card in your hand",
	Count.CREATURES: " for each of your creatures in play",
}

## Amount added to the stat when this ability triggers. Use a negative value
## to reduce it, except for a gain-only change (StatModifier.is_gain_only():
## life), where a negative amount is an error and leaves it as it was.
@export var amount : int = 1:
	set(value):
		if value < 0 and _create_modifier().is_gain_only():
			_refuse("a gain-only ability can't be negative (%d)" % value)
			return
		amount = value
## Which stat(s) of each target change, whichever shift the ability triggers
## in. AUTO: the triggering shift's stat for a CREATURE or MODIFIER, both for
## an INSTANCE (both for the growing abilities). Ignored by thorns, pierce
## and on-hit abilities, which always pick the triggering shift's, and by
## the life abilities, which always pick both (get_affected_stat()).
@export var stat : Stat = Stat.AUTO
## What `amount` is counted per: NONE for a flat amount, HAND or CREATURES
## to multiply it (get_count(), kept up to date). A growing
## ability (is_growing()) never counts: Stash and Pack never go with Grow, so
## setting either on one (in its card's file too, which sets it on load) is
## an error and leaves it NONE. Nor does a gain-only one
## (StatModifier.is_gain_only(): life), whose recount could lower it.
@export var count : Count = Count.NONE:
	set(value):
		if value != Count.NONE and is_growing():
			_refuse("a growing ability can't count (%s)" % COUNT_KEYWORDS[value])
			return
		if value != Count.NONE and _create_modifier().is_gain_only():
			_refuse("a gain-only ability can't count (%s)" % COUNT_KEYWORDS[value])
			return
		count = value

## Logs why a setting was refused (amount, count), naming the card file it
## was loaded from, if any.
func _refuse(reason: String) -> void:
	push_error("StatModifierAbility: %s%s" % [reason,
			"" if resource_path.is_empty() else ", in " + resource_path])

## Triggered by a card attached to a creature (a MODIFIER or an INSTANCE),
## it acts from that creature: "its own stat" is the creature's.
func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func get_description(card: CardData, shift: Shift.Type) -> String:
	return get_amount_text(card, shift)

## What it gives which creatures (_get_targets_text()), counted per what
## (COUNT_EXPLANATIONS) and for how long (_get_lasting_text()): "Gives itself
## +1 day stat during the day.", "Makes the hits of every creature in its
## row give 1 poison during the day." (an OnHit, named by its hits,
## _get_hits_text()), "Makes its hits ignore up to 2 armor during the day."
## (a Piercing, also by its hits).
func get_explanation(card: CardData, shift: Shift.Type) -> String:
	var modifier := _create_modifier()
	var effect := modifier.get_effect_name()
	var change : String
	if modifier is OnHit:
		change = "Makes %s give %d %s" % [_get_hits_text(card, shift), amount, effect.to_lower()]
	elif modifier is Piercing:
		change = "Makes %s ignore up to %d armor" % [_get_hits_text(card, shift), amount]
	elif effect.is_empty():
		change = "Gives %s %+d %s" % [_get_targets_text(card, shift), amount,
				get_stat_words(get_affected_stat(card, shift))]
	else:
		# "1 thorn", "2 thorns": the card face names thorns in the plural ("+1 thorns").
		var words := "thorn" if modifier is Thorns and amount == 1 else effect
		change = "Gives %s %d %s" % [_get_targets_text(card, shift), amount, words]
	return "%s%s %s." % [change, COUNT_EXPLANATIONS[count], _get_lasting_text(card, shift)]

## How long its change lasts, for get_explanation(): as Ability.get_lasting_text()
## says, and for a growing ability (is_growing()) from a persistent card
## "each time it triggers, adding up".
func _get_lasting_text(card: CardData, shift: Shift.Type) -> String:
	if is_growing() and card.is_persistent():
		return "each time it triggers, adding up"
	return get_lasting_text(card, shift, _create_modifier().counts_in_its_shift_only())

## The hits an OnHit or Piercing change is given to, for get_explanation(): "its hits",
## or "its creature's hits" from a card played on one. The neighbour
## abilities name their creatures' ("the hits of every creature in its row").
func _get_hits_text(card: CardData, shift: Shift.Type) -> String:
	return get_anchor_text(card, shift, "its") + " hits"

## A counted amount (Stash, Pack) shows what it gives now, the amount times
## the count (_get_face_count()), in place of the amount per count, colored
## like a stat (CardFace.get_change_color()) when it differs from it: e.g.
## "Stash +3 {day}" with the 3 green for +1 with three cards in the hand.
## The amount per count still shows out of the hand and out of play (e.g. in
## the card viewer), the plain description.
func get_face_description(card: Card, shift: Shift.Type, creatures := -1) -> String:
	var face_count := _get_face_count(card, creatures)
	if face_count < 0:
		return get_description(card.data, shift)
	var per_count := _create_modifier().amount
	var color := CardFace.get_change_color(per_count * face_count, per_count)
	return get_description(card.data, shift).replace(get_amount_text(card.data, shift),
			get_amount_text(card.data, shift, face_count, color))

func affects_creatures() -> bool:
	return true

## A negative amount lowers what it changes, on whichever side (counted or
## not: a counted one is a drawback even while it counts 0).
func is_drawback_for(_side: Side.Type) -> bool:
	return amount < 0

# --- Stats ---

## Which stat(s) of each target this ability changes when `card` triggers it
## in `shift`: `stat`, or for AUTO, _get_auto_stat(). Never AUTO. A modifier
## that counts only in its shift (StatModifier.counts_in_its_shift_only():
## Thorns, OnHit, Piercing) always picks `shift`'s, whatever `stat`, the card type or
## Grow. One that counts in both (StatModifier.counts_in_both_shifts(): Life)
## always picks both.
func get_affected_stat(card: CardData, shift: Shift.Type) -> Stat:
	var modifier := _create_modifier()
	if modifier.counts_in_its_shift_only():
		return _get_shift_stat(shift)
	if modifier.counts_in_both_shifts():
		return Stat.BOTH
	return _get_auto_stat(card, shift) if stat == Stat.AUTO else stat

## What AUTO means for this ability: a persistent card's change counts only
## for the shift it triggers in, an INSTANCE's for both. Growing abilities
## override it.
func _get_auto_stat(card: CardData, shift: Shift.Type) -> Stat:
	return _get_shift_stat(shift) if card.is_persistent() else Stat.BOTH

## The stat of `shift` alone.
static func _get_shift_stat(shift: Shift.Type) -> Stat:
	return Stat.DAY if shift == Shift.Type.DAY else Stat.NIGHT

## The shifts whose stats `affected_stat` (not AUTO) picks.
static func get_stat_shifts(affected_stat: Stat) -> Array[Shift.Type]:
	match affected_stat:
		Stat.DAY: return [Shift.Type.DAY]
		Stat.NIGHT: return [Shift.Type.NIGHT]
	return [Shift.Type.DAY, Shift.Type.NIGHT]

## The amount and what it changes when `card` triggers it in `shift`, for
## descriptions: "+1 {day}", "+1 {thorns} thorns", "{pierce} Pierce +2",
## "Add {poison_hit} Poison 1", after the
## keyword of a counted amount (COUNT_KEYWORDS): "Stash +1 {day}". Named by the
## modifier this ability gives (_create_modifier(),
## StatModifier.get_effect_name(), after its icon, StatModifier.get_token()):
## a stat change by its stat's icon(s)
## (get_stat_text()), an on-hit by "Add", its status's on-hit icon
## and keyword before the amount, pierce by its icon and keyword
## before the amount, thorns by their icon and name after it
## (the shift of both is their slot's, StatModifier.counts_in_its_shift_only()).
## The amount is counted `times` (the amount per
## count by default; get_face_description() passes the count now), and
## shown in `color`, outlined like a changed stat (CardFace.get_changed_bbcode()),
## unless `color` is transparent.
func get_amount_text(card: CardData, shift: Shift.Type, times := 1,
		color := Color.TRANSPARENT) -> String:
	var modifier := _create_modifier()
	var affected_stat := get_affected_stat(card, shift)
	var effect := modifier.get_effect_name()
	if not modifier.get_token().is_empty():
		effect = "%s %s" % [modifier.get_token(), effect]
	var number := ("%d" if modifier is OnHit else "%+d") % (modifier.amount * times)
	if color.a > 0.0:
		number = CardFace.get_changed_bbcode(number, color)
	var amount_text : String
	if modifier is OnHit:
		amount_text = "Add %s %s" % [effect, number]
	elif modifier is Piercing:
		amount_text = "%s %s" % [effect, number]
	else:
		amount_text = "%s %s" % [number, get_stat_text(affected_stat) if effect.is_empty() else effect]
	return amount_text if count == Count.NONE else "%s %s" % [COUNT_KEYWORDS[count], amount_text]

## Names the stat(s) `affected_stat` picks, for descriptions: the {day} or
## {night} icon (AbilityText), or both icons for both stats.
static func get_stat_text(affected_stat: Stat) -> String:
	match affected_stat:
		Stat.DAY: return "{day}"
		Stat.NIGHT: return "{night}"
	return "{day}{night}"

## Names the stat(s) `affected_stat` picks in words, for explanations
## (get_explanation()): "day stat", "night stat" or "day and night stats".
static func get_stat_words(affected_stat: Stat) -> String:
	match affected_stat:
		Stat.DAY: return "day stat"
		Stat.NIGHT: return "night stat"
	return "day and night stats"

# --- Counting ---

## True for the abilities whose change is kept and adds up on every trigger
## (the Grow keyword): GrowingStatAbility, AdjacentGrowingStatAbility and
## their subclasses. They can't count (`count`).
func is_growing() -> bool:
	return false

## How many times `amount` counts now: 1 for Count.NONE; for HAND the cards
## in the player's hand, for CREATURES the player's face-up creatures in play
## (PlayArea.get_creatures(), the card itself included if it is one), or 0
## without a hand or play area. Always the player's, whichever side has the
## card: the monster has no hand, and only one creature.
## Counted when a target gets its change (_affect()). A persistent card's
## (CREATURE or MODIFIER) change is then kept up to date for as long as it
## lasts: it is counted again each time a card enters or leaves the counted
## zone (_keep_counting()), e.g. when the player plays or draws a card. An
## INSTANCE's change is counted once, when it resolves, and keeps that amount
## for good, like its face (CardFace freezes a used-up card's text). A player
## card played from the hand has already left it when it counts.
func get_count() -> int:
	if count == Count.NONE:
		return 1
	var zone := get_counted_zone()
	if zone == null:
		return 0
	if count == Count.HAND:
		return zone.get_cards().size()
	return (zone as PlayArea).get_creatures().size()

## get_count(), but for Pack `creatures` player creatures when it isn't -1:
## a combat forecast's count (CombatForecast, CardForecast).
func _get_count_with(creatures: int) -> int:
	return creatures if count == Count.CREATURES and creatures >= 0 else get_count()

## The count `card`'s face shows (get_face_description()), or -1 to show
## the amount per count: without a count, or for a card neither in play nor
## in the hand. In play, get_count(). In the hand, what it would count if
## played now: the hand without itself, the creatures with itself if it is
## one. A Pack card in play counts `creatures` instead when it isn't -1 (a
## forecast's count, get_face_description()).
func _get_face_count(card: Card, creatures := -1) -> int:
	if count == Count.NONE:
		return -1
	if card.is_in_play():
		return _get_count_with(creatures)
	if not (card.get_parent() is Hand):
		return -1
	if count == Count.HAND:
		return get_count() - 1
	return get_count() + (1 if card.data.has_stats() else 0)

## The zone get_count() counts the cards of: the player's Hand for HAND, the
## player's PlayArea for CREATURES. Null for Count.NONE, or if there is none.
func get_counted_zone() -> CardZone:
	match count:
		Count.HAND: return Hand.get_player_hand()
		Count.CREATURES: return PlayArea.get_for_side(Side.Type.PLAYER)
	return null

## Counts `modifier`, which persistent `card` gave `target`, again
## (get_count(), `per_count` each) each time a card enters or leaves the
## counted zone (get_counted_zone()), until `card`'s trigger ends
## (Card.trigger_ended: it switches shift or leaves play). A change that has
## been removed before that (its target left play or switched shift) may
## still be counted, which does nothing since no card holds it. The target
## and zone are held as WeakRefs, like Ability._on_card_leaves().
func _keep_counting(card: Card, target: Card, modifier: StatModifier, per_count: int) -> void:
	var zone := get_counted_zone()
	if zone == null:
		return
	var target_ref : WeakRef = weakref(target)
	var recount := func() -> void:
		var current : Card = target_ref.get_ref()
		if current != null and current.is_inside_tree():
			modifier.amount = per_count * get_count()
			current.queue_labels()
	zone.child_order_changed.connect(recount)
	var zone_ref : WeakRef = weakref(zone)
	var stop := func() -> void:
		var current_zone : CardZone = zone_ref.get_ref()
		if current_zone != null and current_zone.child_order_changed.is_connected(recount):
			current_zone.child_order_changed.disconnect(recount)
	card.trigger_ended.connect(stop, CONNECT_ONE_SHOT)

# --- Modifiers ---

## Gives `target` a new modifier (give_effects()), kept counted
## (_keep_counting()) from a persistent card; an INSTANCE's is counted once.
## From a persistent card, its modifier on another creature goes when the
## card leaves play.
func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	var modifier := give_effects(card, target.stats, shift)[0] as StatModifier
	_remove_when_leaves(card, target)
	if count != Count.NONE and card.data.is_persistent():
		_keep_counting(card, target, modifier, _create_modifier().amount)

## A new modifier (_create_modifier(), _add_modifier()), counted: times
## get_count(), or for Pack times `creatures` when it isn't -1 (a forecast's
## count, Ability.give_effects()). A persistent card's Pack modifier notes
## its amount per creature, so a forecast's copy can be recounted
## (CreatureStats.set_per_creature()).
func _give_effects(card: Card, target: CreatureStats, shift: Shift.Type,
		creatures: int) -> Array[RefCounted]:
	var modifier := _create_modifier()
	var per_count := modifier.amount
	modifier.amount = per_count * _get_count_with(creatures)
	_add_modifier(card, target, modifier, shift)
	if count == Count.CREATURES and card.data.is_persistent():
		target.set_per_creature(modifier, per_count)
	return [modifier]

## Creates the modifier one target gets each time the ability triggers. A new
## one per target, so removing it can't remove the same change given by
## another card. A StatModifier of `amount`; the thorns, pierce and on-hit
## abilities create a Thorns, a Piercing or an OnHit instead, which also
## names what they change in descriptions (get_amount_text()).
func _create_modifier() -> StatModifier:
	return StatModifier.new(amount)

## Adds `modifier` to `target` for the affected stat(s). By default, if the
## source `card` is persistent (CREATURE or MODIFIER), it is removed when
## `target` leaves `shift`; if it is an INSTANCE, it is permanent.
func _add_modifier(card: Card, target: CreatureStats, modifier: StatModifier, shift: Shift.Type) -> void:
	var affected_stat := get_affected_stat(card.data, shift)
	if not card.data.is_persistent():
		add_permanent(target, modifier, affected_stat)
		return
	for stat_shift in get_stat_shifts(affected_stat):
		target.add_scoped_effect(modifier, stat_shift, shift)

## Adds `modifier` to `target` (a creature's stats) for the
## `affected_stat`(s) until it is removed. Also how the growing abilities add
## their growth.
static func add_permanent(target: CreatureStats, modifier: StatModifier, affected_stat: Stat) -> void:
	for stat_shift in get_stat_shifts(affected_stat):
		target.add_effect(modifier, stat_shift)
