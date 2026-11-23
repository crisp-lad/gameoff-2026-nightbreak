## Changes this card's own stat (or, for a card attached to a creature, the
## creature's) by `amount`. `stat` picks which stat(s) change: by default the
## stat of the shift it triggered in (both stats for an INSTANCE), or the day
## stat, the night stat or both, whichever shift it triggers in. A persistent
## card's (CREATURE or MODIFIER) change lasts for the shift it triggered in,
## even if it is to the other shift's stat: a day ability's +1 night stat is
## +1 life during the day. An INSTANCE's change is permanent.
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
## an INSTANCE (both for the growing abilities).
@export var stat : Stat = Stat.AUTO
## What `amount` is counted per each time a target gets its change: NONE for
## a flat amount, HAND or CREATURES to multiply it (get_count()). A growing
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

func affects_creatures() -> bool:
	return true

## A negative amount lowers what it changes, on whichever side (counted or
## not: a counted one is a drawback even while it counts 0).
func is_drawback_for(_side: Side.Type) -> bool:
	return amount < 0

# --- Stats ---

## Which stat(s) of each target this ability changes when `card` triggers it
## in `shift`: `stat`, or for AUTO, _get_auto_stat(). Never AUTO.
func get_affected_stat(card: CardData, shift: Shift.Type) -> Stat:
	return _get_auto_stat(card, shift) if stat == Stat.AUTO else stat

## What AUTO means for this ability: a persistent card's change counts only
## for the shift it triggers in, an INSTANCE's for both. An on-hit (OnHit)
## counts only for the shift it triggers in either way, like Pierce, so its
## description needn't name a shift. Growing abilities override it.
func _get_auto_stat(card: CardData, shift: Shift.Type) -> Stat:
	if card.is_persistent() or _create_modifier() is OnHit:
		return Stat.DAY if shift == Shift.Type.DAY else Stat.NIGHT
	return Stat.BOTH

## The shifts whose stats `affected_stat` (not AUTO) picks.
static func get_stat_shifts(affected_stat: Stat) -> Array[Shift.Type]:
	match affected_stat:
		Stat.DAY: return [Shift.Type.DAY]
		Stat.NIGHT: return [Shift.Type.NIGHT]
	return [Shift.Type.DAY, Shift.Type.NIGHT]

## The amount and what it changes when `card` triggers it in `shift`, for
## descriptions: "+1 {day}", "+2 day armor", "Poison 1", after the
## keyword of a counted amount (COUNT_KEYWORDS): "Stash +1 {day}". Named by the
## modifier this ability gives (_create_modifier(),
## StatModifier.get_effect_name()): a stat change by its stat's icon(s)
## (get_stat_text()), an on-hit by its status's keyword before the amount
## (its shift is its slot's), anything else by name in its shift(s)
## (get_shift_effect_text()).
func get_amount_text(card: CardData, shift: Shift.Type) -> String:
	var modifier := _create_modifier()
	var affected_stat := get_affected_stat(card, shift)
	var effect := modifier.get_effect_name()
	var amount_text : String
	if modifier is OnHit:
		amount_text = "%s %d" % [effect, modifier.amount]
	else:
		var target := get_stat_text(affected_stat) if effect.is_empty() \
				else get_shift_effect_text(affected_stat, effect)
		amount_text = "%+d %s" % [modifier.amount, target]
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
## Counted each time a target gets its change (_affect()), so it is a
## snapshot, not kept up to date: a persistent card counts again on every
## shift it triggers in, a growing ability adds the count of each trigger to
## the last, and a creature that comes into reach later in the shift
## (Ability._affect_targets()) gets the count of that moment. A player card
## played from the hand has already left it when it counts.
func get_count() -> int:
	match count:
		Count.HAND:
			var hand := Hand.get_player_hand()
			return 0 if hand == null else hand.get_cards().size()
		Count.CREATURES:
			var play_area := PlayArea.get_for_side(Side.Type.PLAYER)
			return 0 if play_area == null else play_area.get_creatures().size()
	return 1

# --- Modifiers ---

## Gives `target` a new modifier (_create_modifier(), _add_modifier()),
## counted (get_count()).
func _affect(card: Card, target: Card, shift: Shift.Type) -> void:
	var modifier := _create_modifier()
	modifier.amount *= get_count()
	_add_modifier(card, target, modifier, shift)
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
