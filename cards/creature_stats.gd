## A card's combat state and the rules that read it: its definition's base
## stats and life (`data`), its effects (CardEffects: stat modifiers, life,
## thorns, on-hit effects, statuses and piercings) and the damage it has
## taken. Card owns one and forwards its stat, damage and effect functions to
## it, where their rules are documented.
##
## It is separate from Card so the same rules can run on a copy (copy()) that
## changes nothing on the board, e.g. to forecast a combat: AttackResolver
## resolves hits on CreatureStats, the card's own during combat (Combat) or
## copies for a forecast. A copy shares its effect objects with the original;
## that is safe because they only change in place when a counted ability's
## zone changes (StatModifierAbility), never during a combat.
##
## Emits `changed` after every change to its effects or damage, so its card
## refreshes its labels.
class_name CreatureStats extends RefCounted

## Emitted after a change to the effects or damage_taken.
signal changed

## The least damage an attack that deals any damage does, however much armor
## the card has (get_hit_damage()).
const MIN_HIT_DAMAGE := 1

## The card's definition, read for its base stats and life. Null for a card
## without one, which has stats 0 and life 1.
var data : CardData

## Damage taken since the card was last healed. It counts against the card's
## life (get_life()), which is the same in both shifts, so it is a plain
## count rather than a StatModifier: a modifier sits on one shift's stat. It
## stays from turn to turn: only leaving play and heal abilities
## (HealAbility, heal()) heal, the monster card heals when it reveals a card
## (Combat), and losing a life gain removes as much damage
## (_remove_lost_life()).
var damage_taken := 0:
	set(value):
		damage_taken = value
		changed.emit()

# Every StatModifier, Thorns, OnHit, status (Poison, Brittle, Frail)
# and Piercing on the card, by lifetime and shift.
var _effects := CardEffects.new()

# --- Lifecycle ---

## A copy with the same data, damage and effects, which can change without
## changing this one (see the class comment). It has no listener on `changed`.
func copy() -> CreatureStats:
	var result := CreatureStats.new()
	result.data = data
	result.damage_taken = damage_taken
	result._effects = _effects.copy()
	return result

# --- Stats ---

func get_base_stat(shift: Shift.Type) -> int:
	return data.get_stat(shift) if data != null else 0

func get_stat(shift: Shift.Type) -> int:
	return get_base_stat(shift) + _effects.get_sum(StatModifier, shift)

## The damage the card deals in `shift`: its stat for that shift, less its
## frailty then (get_frail()), which never takes it below 0. A stat already
## below 0 stays as it is (a hit deals no less than 0, Combat). Only CREATURE
## cards have stats, so other cards deal 0.
func get_damage(shift: Shift.Type) -> int:
	var stat := get_stat(shift)
	return stat - clampi(get_frail(shift), 0, maxi(stat, 0))

## The card's full life without its life gains: CardData.life, never below 1.
func get_base_max_life() -> int:
	return maxi(1, data.get_life()) if data != null else 1

## The card's full life: get_base_max_life() plus its life gains (Life), the
## same in both shifts. Only damage kills a card (is_depleted()). Damage
## taken doesn't lower it; see get_life(). A Life is always added for both
## shifts (Life.counts_in_both_shifts()), so the day's sum is all of them.
func get_max_life() -> int:
	return get_base_max_life() + maxi(0, _effects.get_sum(Life, Shift.Type.DAY))

## The card's remaining life: get_max_life() minus damage_taken. Can be
## negative once more damage was taken than the card has life.
func get_life() -> int:
	return get_max_life() - damage_taken

## True if the card has no life left (below 1).
func is_depleted() -> bool:
	return get_life() < 1

## How many full lives' worth of damage the card has taken: the cards a
## depleted monster card reveals (Combat).
func get_lives_lost() -> int:
	@warning_ignore("integer_division")
	return damage_taken / get_max_life()

## The card's armor in `shift`: its other shift's stat (with modifiers), less
## its brittleness then (get_brittle()), never below 0. So damage and armor swap every shift: the
## day stat deals damage by day and is armor at night, and the night stat the
## other way round. A lowered stat (e.g. a drawback) lowers it too. Each
## attack on the card then deals that much less (get_hit_damage()).
func get_armor(shift: Shift.Type) -> int:
	return maxi(0, get_stat(Shift.opposite(shift)) - get_brittle(shift))

## The card's thorns in `shift`: the sum of its Thorns for that shift, never
## below 0. Each attack that damages it then deals that much back to the
## attacker (Combat).
func get_thorns(shift: Shift.Type) -> int:
	return maxi(0, _effects.get_sum(Thorns, shift))

## The card's poison stacks (Poison) in `shift`, given by hits landed in
## that shift. At the end of the monster's combat in each round of that
## shift it takes that much damage (Combat.poison_tick(), tick_poison()).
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

## The damage an attack dealing `amount` does to the card in `shift`:
## `amount` minus its armor (get_armor()), but never below 1 (MIN_HIT_DAMAGE)
## for an attack that deals any damage, so armor lowers hits but never stops
## them: every attacker counts, and no stat or armor makes a card immune to
## a weaker one. An attack dealing 0 or less does 0. An attack with `pierce`
## (the attacker's get_pierce()) ignores up to that much of the armor, so
## pierce at least as big as the armor ignores all of it. Only attacks are
## changed (Combat): take_damage() itself ignores armor.
func get_hit_damage(amount: int, shift: Shift.Type, pierce := 0) -> int:
	if amount <= 0:
		return 0
	return maxi(MIN_HIT_DAMAGE, amount - maxi(0, get_armor(shift) - pierce))

## Adds `amount` to damage_taken.
func take_damage(amount: int) -> void:
	damage_taken += amount

## Removes all damage taken.
func heal() -> void:
	damage_taken = 0

# --- Poison ---

## Deals the card its poison in `shift` as damage and then lowers that
## poison by `decay` stacks, never below 0 (Combat.poison_tick()). Its poison
## in the other shift waits for a round of that shift. Returns the damage
## dealt: 0, changing nothing, if it has no poison in `shift`.
func tick_poison(decay: int, shift: Shift.Type) -> int:
	var poison := get_poison(shift)
	if poison <= 0:
		return 0
	take_damage(poison)
	add_effect(Poison.new(-mini(decay, poison)), shift)
	return poison

# --- Effects ---

## Adds `effect` counting in `shift` until it is removed.
func add_effect(effect: RefCounted, shift: Shift.Type) -> void:
	_effects.add(effect, shift)
	changed.emit()

## Adds `effect` counting in `shift` until it is removed or the card leaves
## `scope` (clear_scopes_except()).
func add_scoped_effect(effect: RefCounted, shift: Shift.Type, scope: Shift.Type) -> void:
	_effects.add_scoped(effect, shift, scope)
	changed.emit()

## Removes `effect` from every lifetime and shift it was added for.
func remove_effect(effect: RefCounted) -> void:
	var life := get_max_life()
	_effects.erase(effect)
	_remove_lost_life(life)
	changed.emit()

## Removes every effect.
func clear_effects() -> void:
	var life := get_max_life()
	_effects.clear()
	_remove_lost_life(life)
	changed.emit()

## Removes the effects scoped to every shift but `shift`, when the card
## switches to it.
func clear_scopes_except(shift: Shift.Type) -> void:
	var life := get_max_life()
	_effects.clear_scopes_except(shift)
	_remove_lost_life(life)

## After effects were removed, removes as much damage as the full life went
## down from `before` (get_max_life()), never below 0: a life gain (Life)
## takes damage first, so losing it never kills. Every way an effect goes
## (remove_effect(), clear_effects(), clear_scopes_except(),
## remove_effects_from()) calls it, on a forecast's copy too, so a life gain
## that ends with its shift or its source leaving play only takes away the
## life it gave that the card still has. Life never changes in place: its
## ability refuses a count (Life.is_gain_only()).
func _remove_lost_life(before: int) -> void:
	var lost := before - get_max_life()
	if lost > 0 and damage_taken > 0:
		damage_taken = maxi(0, damage_taken - lost)

## Notes that `effect` was given by `source`, a persistent card, so it goes
## when `source` leaves play (remove_effects_from()).
func set_effect_source(effect: RefCounted, source: Card) -> void:
	_effects.set_source(effect, source.get_instance_id())

## Removes every effect `source` gave (set_effect_source()): a persistent
## card's effects on other creatures last only while it stays in play. Run
## for the card's own stats when `source` leaves play (Ability), and for a
## copy's in a forecast (CombatForecast).
func remove_effects_from(source: Card) -> void:
	var life := get_max_life()
	if _effects.erase_from(source.get_instance_id()):
		_remove_lost_life(life)
		changed.emit()

## Notes that `modifier` is a Pack amount of `per_creature` per player
## creature (StatModifierAbility), so a copy can be recounted
## (recount_creatures()).
func set_per_creature(modifier: StatModifier, per_creature: int) -> void:
	_effects.set_per_creature(modifier, per_creature)

## Recounts every Pack amount for `creatures` player creatures. Only for a
## copy (CardEffects.recount()): the card's own are kept counted by their
## ability.
func recount_creatures(creatures: int) -> void:
	_effects.recount(creatures)
	changed.emit()

# --- Attack effects ---

## How much of the defender's armor the card's attacks in `shift` ignore
## (get_hit_damage(), Combat): the sum of its Piercings for that shift, never
## below 0.
func get_pierce(shift: Shift.Type) -> int:
	return maxi(0, _effects.get_sum(Piercing, shift))

## The on-hit effects the card's attacks in `shift` give the defender
## (Combat, add_status()).
func get_on_hit(shift: Shift.Type) -> Array[OnHit]:
	var on_hit : Array[OnHit] = []
	for effect in _effects.get_all(OnHit, shift):
		on_hit.append(effect as OnHit)
	return on_hit

## The stacks of `status` each hit of the card's attacks in `shift` gives
## the defender: the sum of its on-hit effects of that status (get_on_hit()).
func get_on_hit_amount(status: OnHit.Status, shift: Shift.Type) -> int:
	var total := 0
	for effect in get_on_hit(shift):
		if effect.status == status:
			total += effect.amount
	return total

## Gives the card the status of one hit by an attacker with `on_hit` landed
## in `shift` (OnHit.create_status()), counting in that shift only, until it
## leaves play: stacks from every hit add up.
func add_status(on_hit: OnHit, shift: Shift.Type) -> void:
	add_effect(on_hit.create_status(), shift)
