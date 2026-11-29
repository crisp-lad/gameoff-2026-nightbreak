## Resolves the combat at the end of a turn (TurnManager.end_turn()): the
## attacks of the side whose turn ends, and after the monster's, the poison
## (below). The attacks play one hit
## at a time with an animation and a pause after each, so the player can follow
## them. Every face-up CREATURE on the side whose turn ends hits the leftmost
## face-up CREATURE on the other side for its damage in the current shift
## (Card.get_damage()). With one monster card, that means every player card
## hits the monster card, and the monster card hits only the player's leftmost
## creature, so the player picks which creature takes the hits by the order
## they play them in.
## A player creature the player holds back (Card.held_back,
## PlayArea.set_held_back()) doesn't attack (get_attackers()), e.g. to keep it
## from dying to a thorny monster card; it still defends as usual. "Holds
## back" floats up from it as its side's attacks start.
## A creature's life (Card.get_life(), CardData.life) is the same in both
## shifts. Its armor is its other shift's stat (Card.get_armor()), so damage
## and armor swap every shift.
## A hit on a player creature that deals more than its remaining life spills
## over: the creature takes only its remaining life, and the rest carries on
## as the same hit to the next creature to its right, whose own armor
## applies to it, and so on down the row. Past the last creature the
## rest is lost. A later attacker hits the leftmost player creature still
## alive. The monster card takes all the damage of a hit, since its reveals
## count every full life's worth (below).
## A defender's armor in the current shift (Card.get_armor(): its other
## shift's stat, less its brittleness) lowers the damage of each hit by that much
## (Card.get_hit_damage()), less the attacker's pierce then: it ignores up
## to that much armor (Card.get_pierce(), PierceAbility), but never below 1
## (CreatureStats.MIN_HIT_DAMAGE): armor lowers hits but never blocks them, so every
## attacker counts and no defender is immune to weaker ones.
## Every hit, a spilled one included, gives the defender the
## statuses of the attacker's on-hit effects in the current shift
## (Card.get_on_hit(), Card.add_status(), e.g. PoisonAbility): Poison,
## Brittle (less armor in that shift) or Frail (less damage in that shift),
## which stack and stay until the defender leaves play. A hit's own
## statuses don't change that hit, only later ones (AttackResolver.attack()).
## A defender's thorns in the current shift (Card.get_thorns(), e.g.
## ThornsAbility) deal that much damage back to the attacker for every hit
## on it, a spilled hit included (each creature it reaches hits back with
## its own thorns), even one that deals 0 (AttackResolver.attack()).
## The rules of one attack are in AttackResolver, which works on the cards'
## stats (Card.stats, CreatureStats) so a forecast can run them on copies;
## this class picks attackers and targets, and plays, logs and announces
## each hit as its lunge lands (_hit()).
## Thorns aren't an attack: the attacker's armor doesn't block them and no EventBus.hit is emitted.
## Defenders, then attackers (which thorns may have depleted), are checked
## once every hit is done, so damage past a card's life still counts:
## - A player card with no life left is discarded.
## - A monster card with no life left is fully healed, and the monster reveals
##   one face-down card for each full life's worth of damage it took (twice its
##   life reveals two), left to right. Each is first shown large in the middle
##   of the screen (RevealDisplay), then flies back to its place in the row and
##   triggers its ability there.
##   If every card was already revealed, the monster card is discarded
##   instead, which wins the game (TurnManager).
## A card discarded this way is killed (Card.kill()), which emits
## EventBus.killed for its side.
## If the other side has no creature to hit, each attacker lunges at its empty
## play area instead and the side is hit directly. A direct hit on the player
## discards random cards from their hand, one for each card of the
## monster's deck, hidden or revealed, and at least MIN_DIRECT_HIT_DISCARDS
## (get_direct_hit_discards()). A monster's deck size follows its rarity
## (MonsterData.DECK_SIZES), so rarer monsters make the player discard more.
## A floating text over the play area says how many.
## Damage stays on a card that survives (Card.damage_taken) until it leaves
## play: cards don't heal between turns. Only a heal ability (HealAbility)
## heals a card, fully, and the monster card heals fully when it runs out of
## life and reveals a card; its statuses stay.
##
## Poison (poison_tick()) hurts once a round, at the end of the monster's
## combat, after its attacks and their defeats (resolve()): every creature on both sides takes damage
## equal to its poison stacks in the round's shift (Card.get_poison(),
## CreatureStats.tick_poison()): poison counts only in the shift of the hit
## that gave it, so poison given by day waits through night rounds. It isn't an attack: armor
## doesn't block it, it sets off no thorns and no EventBus.hit is emitted
## (each creature it hurts plays Audio.Sfx.ON_HIT_DAMAGE instead).
## Then each poisoned creature loses POISON_DECAY of those stacks, so poison wears
## off unless new hits keep it up.
## The creatures it depletes are then defeated as in combat (_defeat()): a
## player creature is killed, the monster card heals and reveals cards.
##
## Fatigue (fatigue()) makes passing cost something, and keeps a player with
## no cards left from holding out forever behind creatures nobody can kill:
## each player turn ended without playing a card (TurnManager) makes the
## monster stronger right after the monster's combat that round. Every
## monster creature (in practice its card) gets a lasting +1 to both its day
## and night stats the first time, and 1 more each time after in the fight
## (FATIGUE_START, then +1), so +1, then +2 (3 in all), then +3 (6 in all).
## Both stats grow, so the monster hits harder and has more armor in either
## shift. It grows rather than staying the same so a row of high-life
## creatures can't hold out for long either. The bonus lands after the
## monster's combat (its attacks and the poison), so it first counts in the
## next round.
## "Fatigue" floats up over the monster's play area.
##
## Every hit, thorns and poison damage, the statuses a hit gives, each
## fatigue bonus and each reveal is logged for the combat log (EventBus.logged, CombatLog),
## with the numbers that went into it.
class_name Combat extends Node

## How far an attacker lunges, as a fraction of the distance to its target.
const LUNGE_REACH := 0.6
## Tint a hit card flashes, and the color of the damage number.
const HIT_COLOR := Color(1.0, 0.3, 0.3)
## Horizontal offsets a hit card shakes through, ending back in place.
const SHAKE_OFFSETS : Array[float] = [10.0, -10.0, 5.0, 0.0]
## Fewest cards a direct hit on the player discards from their hand
## (get_direct_hit_discards()).
const MIN_DIRECT_HIT_DISCARDS := 1
## The sides poison hurts, and then defeats, in order (poison_tick()).
const POISON_ORDER : Array[Side.Type] = [Side.Type.MONSTER, Side.Type.PLAYER]
## Poison stacks each poisoned creature loses once a round, once its poison
## has hurt (poison_tick(), CreatureStats.tick_poison()).
const POISON_DECAY := 1
## Bonus the first fatigue gives each monster creature's stats; it grows by 1
## on each fatigue after that.
const FATIGUE_START := 1
## Floated up from each creature held back as its side's attacks start.
const HELD_BACK_TEXT := "Holds back"
## Floated up over the monster's play area when fatigue strikes.
const FATIGUE_TEXT := "Fatigue! Monster +%d"
## Width of the text a direct hit floats over the play area.
const DIRECT_HIT_TEXT_WIDTH := 600.0
## How far the damage number floats up while it fades.
const DAMAGE_RISE := 80.0

## Seconds an attacker takes to lunge at its target and back. The hit lands
## halfway.
@export var lunge_duration : float = 0.4
## Seconds a hit card flashes and shakes. The damage number fades over twice
## as long.
@export var hit_duration : float = 0.4
## Seconds of pause after each hit and after each revealed card.
@export var pause : float = 0.6
## Most seconds a side's attacks take in all: each attacker's lunge and the
## pause after it, the hit effects sped up with them. A side whose attacks
## would take longer (one attack of lunge_duration + pause per attacker)
## plays them faster, all by the same factor, so they end in this time
## (_attack_speed). The defeats and the monster's reveals after them keep
## their own timing: a revealed card is there to be read.
@export var max_attacks_duration : float = 2.0
## Seconds the text of a direct hit on the player floats and fades, long
## enough to read. It stays on into the player's turn.
@export var direct_hit_text_duration : float = 2.0
## Shows each revealed card large before it triggers. Set in the scene.
## Without one, cards are revealed in place.
@export var reveal_display : RevealDisplay

# Bonus the next fatigue gives. The scene is reloaded for every game, so it
# starts over each fight.
var _fatigue_bonus := FATIGUE_START
# Where each attacker in the middle of a lunge rests (_lunge()). Thorns shake
# an attacker while it is lunging (_hit()); its shake settles here, not
# at the far end of the lunge, where it would otherwise leave the card once
# the lunge's shorter return has ended.
var _rest_positions : Dictionary[Card, Vector2] = {}
# How many times faster than normal the attacks being resolved play (1 or
# more, see max_attacks_duration): every lunge, hit effect and pause after a
# lunge is divided by it (_attack_seconds()). 1 outside a side's attacks.
var _attack_speed := 1.0

# --- Resolution ---

## Resolves `side`'s combat: its attacks on the other side's cards, and
## after the monster's, the poison (poison_tick()). A coroutine: await it to
## continue once every hit and its consequences have played. Does nothing
## without a shift token, since the shift decides each card's damage and armor.
func resolve(side: Side.Type) -> void:
	await _resolve_attacks(side)
	if side == Side.Type.MONSTER:
		await poison_tick()

func _resolve_attacks(side: Side.Type) -> void:
	var token := ShiftToken.get_shift_token()
	var attacking := PlayArea.get_for_side(side)
	var defending := PlayArea.get_for_side(Side.opposite(side))
	if token == null or attacking == null or defending == null:
		return
	var shift := token.shift_type
	var creatures := attacking.get_creatures()
	var attackers := get_attackers(creatures)
	for creature in creatures:
		if not attackers.has(creature):
			EventBus.logged.emit("%s holds back" % CombatLog.name_of(creature))
			_float_text(creature, HELD_BACK_TEXT, Vector2(0.0, creature.size.y / 3.0), creature.size.x,
					hit_duration * 2.0)
	if attackers.is_empty():
		return
	var defenders := defending.get_creatures()
	_attack_speed = get_attack_speed(attackers.size())
	if defenders.is_empty():
		for attacker in attackers:
			await _attack_directly(attacker, defending)
		_attack_speed = 1.0
		return
	var targets := get_targets(defenders, defending.side)
	var target_stats := _stats_of(targets)
	for attacker in attackers:
		await _attack(attacker, targets, target_stats, shift)
	_attack_speed = 1.0
	await _defeat_depleted(targets, defending)
	await _defeat_depleted(attackers, attacking)

## The creatures of `creatures` (the face-up creatures of a side, left to
## right) that attack: those not held back (Card.held_back). A creature in
## `holds` counts as held back or not by its value there instead, for a
## forecast weighing a hold (CombatForecast.predict()).
static func get_attackers(creatures: Array[Card], holds: Dictionary[Card, bool] = {}) -> Array[Card]:
	return creatures.filter(func(creature: Card) -> bool:
		return not holds.get(creature, creature.held_back))

## The creatures of `defenders` (the face-up creatures of `side`, left to
## right) a hit can reach: down the row for the player, only the monster
## card for the monster (see the class comment).
static func get_targets(defenders: Array[Card], side: Side.Type) -> Array[Card]:
	return defenders if side == Side.Type.PLAYER else defenders.slice(0, 1)

## How many times faster than normal `attackers` attacks play: 1 while
## they fit in max_attacks_duration, else as much faster as makes them fit.
func get_attack_speed(attackers: int) -> float:
	var normal := attackers * (lunge_duration + pause)
	if max_attacks_duration <= 0.0 or normal <= max_attacks_duration:
		return 1.0
	return normal / max_attacks_duration

# `seconds` of an attack's animation, sped up for the attacks being resolved
# (_attack_speed).
func _attack_seconds(seconds: float) -> float:
	return seconds / _attack_speed

# Lunges `attacker` at the first of `targets` with life left
# (AttackResolver.first_alive()) and resolves its attack as it lands
# (_hit()). `target_stats` are the targets' own stats, in the same order.
func _attack(attacker: Card, targets: Array[Card], target_stats: Array[CreatureStats],
		shift: Shift.Type) -> void:
	var index := AttackResolver.first_alive(target_stats)
	await _lunge(attacker, targets[index].global_position,
			_hit.bind(attacker, targets, target_stats, index, shift))

static func _stats_of(cards: Array[Card]) -> Array[CreatureStats]:
	var result : Array[CreatureStats] = []
	for card in cards:
		result.append(card.stats)
	return result

# Lunges at the middle of `play_area`, which has no creature to hit.
func _attack_directly(attacker: Card, play_area: PlayArea) -> void:
	var target := play_area.get_global_center() - attacker.size / 2.0
	await _lunge(attacker, target, _hit_directly.bind(attacker, play_area))

## How many cards a direct hit by `attacker` makes the player discard: one
## for each card in its row that isn't a creature, hidden or revealed (for
## the monster, its deck: revealed cards stay in the row, see Monster), and
## at least MIN_DIRECT_HIT_DISCARDS.
static func get_direct_hit_discards(attacker: Card) -> int:
	var deck_cards := 0
	var play_area := attacker.get_play_area()
	if play_area != null:
		for card in play_area.get_cards():
			if card.data != null and not card.data.has_stats():
				deck_cards += 1
	return maxi(deck_cards, MIN_DIRECT_HIT_DISCARDS)

# The player discards from their hand (get_direct_hit_discards()); the
# monster has no hand, so a direct hit on it only emits `hit`.
func _hit_directly(attacker: Card, play_area: PlayArea) -> void:
	EventBus.hit.emit(play_area.side)
	var hand := Hand.get_player_hand()
	var who := CombatLog.side_name(play_area.side).to_lower()
	if play_area.side != Side.Type.PLAYER or hand == null:
		EventBus.logged.emit("%s hits the %s directly" % [CombatLog.name_of(attacker), who])
		return
	var amount := get_direct_hit_discards(attacker)
	EventBus.logged.emit("%s hits the %s directly: discard %s" % [CombatLog.name_of(attacker), who,
			Ability.count_text(amount, "card")])
	hand.discard_random(amount)
	_float_text(play_area, "Hit! Discard %s" % Ability.count_text(amount, "card"),
			_play_area_text_position(play_area), DIRECT_HIT_TEXT_WIDTH, direct_hit_text_duration)

# Resolves `attacker`'s attack on targets[index] (AttackResolver.attack(),
# which changes the cards' stats), then shows, logs and announces each of its
# hits in order: the first on targets[index], then each one damage spilled on
# to (see the class comment), and the thorns each target dealt back.
func _hit(attacker: Card, targets: Array[Card], target_stats: Array[CreatureStats], index: int,
		shift: Shift.Type) -> void:
	for hit in AttackResolver.attack(attacker.stats, target_stats, index, shift):
		var target := targets[hit.target]
		_log_hit(attacker, target, hit, shift)
		EventBus.hit.emit((target.get_parent() as PlayArea).side)
		_play_hit_effect(target, hit.get_taken())
		if hit.thorns > 0:
			EventBus.logged.emit("%s's thorns deal %d back to %s, life %d/%d" % [CombatLog.name_of(target),
					hit.thorns, CombatLog.name_of(attacker), hit.attacker_life, attacker.get_max_life()])
			_play_hit_effect(attacker, hit.thorns)

# Logs `hit` (_hit()) on `target`: its damage against the target's armor,
# what it did and spilled on, and the statuses it leaves the target with if
# the attacker gives any.
static func _log_hit(attacker: Card, target: Card, hit: AttackResolver.Hit, shift: Shift.Type) -> void:
	var armor_text := "armor %d" % hit.armor
	if hit.pierce > 0:
		armor_text += ", pierce %d" % hit.pierce
	var text := "%s hits %s%s: %d damage, %s → %d" % [CombatLog.name_of(attacker),
			CombatLog.name_of(target), " (spilled on)" if hit.spilled else "", hit.damage, armor_text,
			hit.amount]
	if hit.spill > 0:
		text += " (%d spills on)" % hit.spill
	text += ", life %d/%d" % [hit.target_life, target.get_max_life()]
	if not attacker.get_on_hit(shift).is_empty():
		text += ", now " + CombatLog.statuses_of(target, shift)
	EventBus.logged.emit(text)

# Defeats each of `cards` (in `play_area`) with no life left. Skips a card
# that has left play since `cards` was read: a defeat before it can reveal a
# card whose shift makes another card kill it (PlayerKillAbility), and once
# its flight to the discard pile ends it is freed.
func _defeat_depleted(cards: Array[Card], play_area: PlayArea) -> void:
	for card in cards:
		if is_instance_valid(card) and card.is_in_play() and card.is_depleted():
			await _defeat(card, play_area)

# The player loses a defeated card. The monster card instead heals and the
# monster reveals cards: one per full life's worth of damage taken, so the
# damage is read before healing. Once the monster has no face-down card left,
# its card is lost like a player's.
func _defeat(card: Card, play_area: PlayArea) -> void:
	if is_lost_when_depleted(play_area):
		card.kill()
		return
	var reveals := card.stats.get_lives_lost()
	EventBus.logged.emit("%s is out of life (%d damage taken): heals and reveals %s" % [
			CombatLog.name_of(card), card.damage_taken, Ability.count_text(reveals, "card")])
	card.heal()
	for i in reveals:
		var revealed := play_area.get_next_reveal()
		if revealed == null:
			return
		if reveal_display != null:
			await reveal_display.show_card(revealed)
		EventBus.logged.emit("Reveals %s" % CombatLog.name_of(revealed, true))
		revealed.revealed = true
		await _pause()

## True if a card in `play_area` with no life left is lost (killed): every
## player card, and the monster card once the monster has no face-down card
## left. Otherwise the monster card heals and reveals cards (_defeat()).
static func is_lost_when_depleted(play_area: PlayArea) -> bool:
	return play_area.side == Side.Type.PLAYER or not play_area.has_face_down_card()

# --- Poison ---

## Deals every creature on both sides its poison in the current shift as
## damage, then defeats
## those it depletes (see the class comment). resolve() calls it at the end
## of the monster's combat.
## A coroutine: await it to continue once every defeat and reveal has
## played. Does nothing without a shift token.
func poison_tick() -> void:
	var token := ShiftToken.get_shift_token()
	if token == null:
		return
	var shift := token.shift_type
	var poisoned := false
	for side in POISON_ORDER:
		var play_area := PlayArea.get_for_side(side)
		if play_area == null:
			continue
		for creature in play_area.get_creatures():
			var poison := creature.stats.tick_poison(POISON_DECAY, shift)
			if poison > 0:
				poisoned = true
				_play_hit_effect(creature, poison)
				Audio.play_sfx(Audio.Sfx.ON_HIT_DAMAGE)
				EventBus.logged.emit("Poison deals %d to %s, life %d/%d, poison left %d" % [poison,
						CombatLog.name_of(creature), creature.get_life(), creature.get_max_life(),
						creature.get_poison(shift)])
	if not poisoned:
		return
	await _pause()
	for side in POISON_ORDER:
		var play_area := PlayArea.get_for_side(side)
		if play_area != null:
			await _defeat_depleted(play_area.get_creatures(), play_area)

# --- Fatigue ---

## Bonus the next fatigue will give each monster creature's stats.
func get_next_fatigue() -> int:
	return _fatigue_bonus

## Gives every monster creature the next fatigue's bonus to both its stats,
## for the rest of the fight, and adds 1 to the bonus of the next one (see
## the class comment). Call it after the monster's combat in a round
## whose player turn ended without a card played. Not a coroutine: its text
## floats on while the turn goes on. Does nothing without a monster play
## area.
func fatigue() -> void:
	var play_area := PlayArea.get_for_side(Side.Type.MONSTER)
	if play_area == null:
		return
	var amount := _fatigue_bonus
	_fatigue_bonus += 1
	var creatures := play_area.get_creatures()
	if creatures.is_empty():
		EventBus.logged.emit("No card played: fatigue gives the monster +%d (no creature in play)" % amount)
		return
	_float_text(play_area, FATIGUE_TEXT % amount, _play_area_text_position(play_area),
			DIRECT_HIT_TEXT_WIDTH, direct_hit_text_duration)
	for creature in creatures:
		creature.add_modifier(StatModifier.new(amount))
		EventBus.logged.emit("No card played: fatigue gives %s +%d to both stats, now %d day, %d night" % [
				CombatLog.name_of(creature), amount, creature.get_stat(Shift.Type.DAY),
				creature.get_stat(Shift.Type.NIGHT)])

# --- Animation ---

# Lunges `attacker` towards `target` (where its top-left corner would be on
# the target, in global coordinates) and back, calls `on_hit` at the far end,
# then pauses, all sped up with the attacks (_attack_seconds()). While
# animations are off (Animations), only calls `on_hit`.
func _lunge(attacker: Card, target: Vector2, on_hit: Callable) -> void:
	if not Animations.enabled:
		on_hit.call()
		return
	var start := attacker.position
	_rest_positions[attacker] = start
	var play_area := attacker.get_parent() as PlayArea
	var reach := (play_area.to_local(target) - start) * LUNGE_REACH
	var z := attacker.z_index
	attacker.z_index = Card.MOVING_Z_INDEX
	var half := _attack_seconds(lunge_duration) / 2.0
	var tween := attacker.create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(attacker, "position", start + reach, half).set_ease(Tween.EASE_IN)
	tween.tween_callback(on_hit)
	tween.tween_property(attacker, "position", start, half).set_ease(Tween.EASE_OUT)
	await tween.finished
	_rest_positions.erase(attacker)
	attacker.z_index = z
	await Animations.wait(self, _attack_seconds(pause))

# Flashes and shakes `target` and floats its damage number up from it, sped
# up with the attacks (_attack_seconds()). Not awaited: the attack continues
# while it plays. Skipped while animations are off (Animations).
func _play_hit_effect(target: Card, amount: int) -> void:
	if not Animations.enabled:
		return
	var duration := _attack_seconds(hit_duration)
	target.modulate = HIT_COLOR
	target.create_tween().tween_property(target, "modulate", Color.WHITE, duration)
	var shake := target.create_tween()
	var rest : Vector2 = _rest_positions.get(target, target.position)
	var start_x := rest.x
	for offset in SHAKE_OFFSETS:
		shake.tween_property(target, "position:x", start_x + offset, duration / SHAKE_OFFSETS.size())
	_float_text(target, "-%d" % amount, Vector2(0.0, target.size.y / 3.0), target.size.x, duration * 2.0)

# Where text floated over `play_area` as a whole starts, in its local
# coordinates: centred, DIRECT_HIT_TEXT_WIDTH wide.
static func _play_area_text_position(play_area: PlayArea) -> Vector2:
	return play_area.to_local(play_area.get_global_center()) \
			- Vector2(DIRECT_HIT_TEXT_WIDTH / 2.0, UiTheme.font_size(UiTheme.FontSize.NUMBER))

# Floats `text` up from `local_position` in `parent`, centred in `width`, in
# HIT_COLOR, while it fades over `duration` seconds. Not awaited. Skipped
# while animations are off (Animations).
func _float_text(parent: Node, text: String, local_position: Vector2, width: float,
		duration: float) -> void:
	if not Animations.enabled:
		return
	var label := OutlinedLabel.new(UiTheme.FontSize.NUMBER)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = width
	label.position = local_position
	label.add_theme_color_override(&"font_color", HIT_COLOR)
	parent.add_child(label)
	var fade := label.create_tween().set_parallel()
	fade.tween_property(label, "position:y", label.position.y - DAMAGE_RISE, duration)
	fade.tween_property(label, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(label.queue_free)

func _pause() -> void:
	await Animations.wait(self, pause)
