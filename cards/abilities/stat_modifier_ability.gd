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
## into reach later in the shift (Ability._affect_targets()). The armor and
## thorns abilities (ArmorAbility, ThornsAbility and their siblings) give
## armor or thorns instead of a stat change by overriding only
## _create_modifier(): their descriptions name what the modifier changes
## (get_amount_text()). The on-hit abilities (PoisonAbility, BrittleAbility,
## FrailAbility and their neighbour versions) give an OnHit the same way.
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

## Amount added to the stat when this ability triggers. Use a negative value
## to reduce it.
@export var amount : int = 1
## Which stat(s) of each target change, whichever shift the ability triggers
## in. AUTO: the triggering shift's stat for a CREATURE or MODIFIER, both for
## an INSTANCE (both for the growing abilities). Ignored by thorns and
## on-hit abilities, which always pick the triggering shift's
## (get_affected_stat()).
@export var stat : Stat = Stat.AUTO
## What `amount` is counted per: NONE for a flat amount, HAND or CREATURES
## to multiply it (get_count(), kept up to date). A growing
## ability (is_growing()) never counts: Stash and Pack never go with Grow, so
## setting either on one (in its card's file too, which sets it on load) is
## an error and leaves it NONE.
@export var count : Count = Count.NONE:
	set(value):
		if value != Count.NONE and is_growing():
			push_error("StatModifierAbility: a growing ability can't count (%s)%s"
					% [COUNT_KEYWORDS[value], "" if resource_path.is_empty() else ", in " + resource_path])
			return
		count = value

## Triggered by a card attached to a creature (a MODIFIER or an INSTANCE),
## it acts from that creature: "its own stat" is the creature's.
func trigger_ability(card: Card, shift: Shift.Type) -> void:
	_affect_targets(card, shift)

func get_description(card: CardData, shift: Shift.Type) -> String:
	return get_amount_text(card, shift)

## A counted amount (Stash, Pack) shows what it gives now, the amount times
## the count (_get_face_count()), in place of the amount per count, colored
## like a stat (CardFace.get_change_color()) when it differs from it: e.g.
## "Stash +3 {day}" with the 3 green for +1 with three cards in the hand.
## The amount per count still shows out of the hand and out of play (e.g. in
## the card viewer), the plain description.
func get_face_description(card: Card, shift: Shift.Type) -> String:
	var face_count := _get_face_count(card)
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
## Thorns, OnHit) always picks `shift`'s, whatever `stat`, the card type or
## Grow.
func get_affected_stat(card: CardData, shift: Shift.Type) -> Stat:
	if _create_modifier().counts_in_its_shift_only():
		return _get_shift_stat(shift)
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
## descriptions: "+1 {day}", "+2 day armor", "+1 thorns",
## "Apply {poison_hit} Poison 1", after the
## keyword of a counted amount (COUNT_KEYWORDS): "Stash +1 {day}". Named by the
## modifier this ability gives (_create_modifier(),
## StatModifier.get_effect_name()): a stat change by its stat's icon(s)
## (get_stat_text()), an on-hit by "Apply", its status's on-hit icon
## (OnHit.get_token()) and keyword before the amount (its shift is its
## slot's), thorns by name alone (their shift is their slot's too,
## StatModifier.counts_in_its_shift_only()), anything else by name in its
## shift(s) (get_shift_effect_text()). The amount is counted `times` (the amount per
## count by default; get_face_description() passes the count now), and
## wrapped in a BBCode `color` tag unless `color` is transparent.
func get_amount_text(card: CardData, shift: Shift.Type, times := 1,
		color := Color.TRANSPARENT) -> String:
	var modifier := _create_modifier()
	var affected_stat := get_affected_stat(card, shift)
	var effect := modifier.get_effect_name()
	var number := ("%d" if modifier is OnHit else "%+d") % (modifier.amount * times)
	if color.a > 0.0:
		number = "[color=#%s]%s[/color]" % [color.to_html(false), number]
	var amount_text : String
	if modifier is OnHit:
		amount_text = "Apply %s %s %s" % [(modifier as OnHit).get_token(), effect, number]
	else:
		var target := effect
		if effect.is_empty():
			target = get_stat_text(affected_stat)
		elif not modifier.counts_in_its_shift_only():
			target = get_shift_effect_text(affected_stat, effect)
		amount_text = "%s %s" % [number, target]
	return amount_text if count == Count.NONE else "%s %s" % [COUNT_KEYWORDS[count], amount_text]

## Names the stat(s) `affected_stat` picks, for descriptions: the {day} or
## {night} icon (AbilityText), or both icons for both stats.
static func get_stat_text(affected_stat: Stat) -> String:
	match affected_stat:
		Stat.DAY: return "{day}"
		Stat.NIGHT: return "{night}"
	return "{day}{night}"

## Names `effect` (e.g. "armor", "thorns") in the shift(s) `affected_stat`
## picks, for descriptions: "day armor", "night armor", or "armor" for both.
static func get_shift_effect_text(affected_stat: Stat, effect: String) -> String:
	match affected_stat:
		Stat.DAY: return "day " + effect
		Stat.NIGHT: return "night " + effect
	return effect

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
## Counted when a target gets its change (_affect()), then kept up to date
## for as long as the change lasts: it is counted again each time a card
## enters or leaves the counted zone (_keep_counting()), e.g. when the player
## plays or draws a card. That holds for an INSTANCE's permanent change too,
## after the INSTANCE itself is gone. A player card played from the hand has
## already left it when it counts.
func get_count() -> int:
	if count == Count.NONE:
		return 1
	var zone := get_counted_zone()
	if zone == null:
		return 0
	if count == Count.HAND:
		return zone.get_cards().size()
	return (zone as PlayArea).get_creatures().size()

## The count `card`'s face shows (get_face_description()), or -1 to show
## the amount per count: without a count, or for a card neither in play nor
## in the hand. In play, get_count(). In the hand, what it would count if
## played now: the hand without itself, the creatures with itself if it is
## one.
func _get_face_count(card: Card) -> int:
	if count == Count.NONE:
		return -1
	if card.is_in_play():
		return get_count()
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

## Counts `modifier`, which `card` gave `target`, again (get_count(),
## `per_count` each) each time a card enters or leaves the counted zone
## (get_counted_zone()), for as long as the change lasts: from a persistent
## card until its trigger ends (Card.trigger_ended: it switches shift or
## leaves play), from an INSTANCE, whose change is permanent, until `target`
## leaves play (which drops its modifiers). A persistent card's change that
## has been removed before that (its target left play or switched shift) may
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
			current.update_labels()
	zone.child_order_changed.connect(recount)
	var zone_ref : WeakRef = weakref(zone)
	var stop := func() -> void:
		var current_zone : CardZone = zone_ref.get_ref()
		if current_zone != null and current_zone.child_order_changed.is_connected(recount):
			current_zone.child_order_changed.disconnect(recount)
	var ended := card.trigger_ended if card.data.is_persistent() else target.tree_exiting
	ended.connect(stop, CONNECT_ONE_SHOT)

# --- Modifiers ---

## Gives `target` a new modifier (_create_modifier(), _add_modifier()),
## counted (get_count()) and kept counted (_keep_counting()).
func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	var modifier := _create_modifier()
	var per_count := modifier.amount
	modifier.amount = per_count * get_count()
	_add_modifier(card, target, modifier, shift)
	if count != Count.NONE:
		_keep_counting(card, target, modifier, per_count)
	# A card leaving play drops its own modifiers, so only modifiers on
	# other cards need removing when `card` leaves.
	if target != card and card.data.is_persistent():
		_on_card_leaves(card, target,
				func(current: Card) -> void: current.remove_modifier(modifier))

## Creates the modifier one target gets each time the ability triggers. A new
## one per target, so removing it can't remove the same change given by
## another card. A StatModifier of `amount`; the armor, thorns and on-hit
## abilities create an Armor, a Thorns or an OnHit instead, which also names
## what they change in descriptions (get_amount_text()).
func _create_modifier() -> StatModifier:
	return StatModifier.new(amount)

## Adds `modifier` to `target` for the affected stat(s). By default, if the
## source `card` is persistent (CREATURE or MODIFIER), it is removed when
## `target` leaves `shift`; if it is an INSTANCE, it is permanent.
func _add_modifier(card: Card, target: Card, modifier: StatModifier, shift: Shift.Type) -> void:
	var affected_stat := get_affected_stat(card.data, shift)
	if not card.data.is_persistent():
		add_permanent(target, modifier, affected_stat)
		return
	for stat_shift in get_stat_shifts(affected_stat):
		target.add_shift_modifier(modifier, stat_shift, shift)

## Adds `modifier` to `target` for the `affected_stat`(s) until it is
## removed. Also how the growing abilities add their growth.
static func add_permanent(target: Card, modifier: StatModifier, affected_stat: Stat) -> void:
	for stat_shift in get_stat_shifts(affected_stat):
		target.add_stat_modifier(modifier, stat_shift)
