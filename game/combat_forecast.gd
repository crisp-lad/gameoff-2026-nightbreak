## What the rest of the round's fighting is expected to do to the creatures
## in play: the player's combat, then the monster's, its poison included
## (Combat.resolve()), in the current shift. It runs the same rules as the
## real combat on copies of the creatures' stats (CreatureStats.copy(),
## AttackResolver) and changes nothing on the board. predict() makes one;
## read each creature's expected stats with get_stats() and whether it dies
## with is_killed(), or what each card in play shows with
## get_card_forecast().
##
## Between hits it follows what the row does when a creature dies, as the
## game does after each death (Card.discard(), PlayArea.react_to_row_change()):
## - the effects the dead creature and the cards attached to it gave other
##   creatures go (CreatureStats.remove_effects_from()),
## - Pack amounts are recounted for the player creatures left
##   (CreatureStats.recount_creatures()),
## - the abilities of the cards left reach the creatures that have come into
##   reach (Ability.RowReaction.preview()), e.g. a neighbour buff, or a
##   neighbour heal that saves a depleted creature before its defeat is
##   checked.
## Defeats are checked one creature at a time, in the order Combat checks
## them, so such a heal counts as it does in the game.
##
## Creatures held back (Card.held_back) don't attack, as in Combat
## (Combat.get_attackers()); predict() can also forecast as if others were,
## or weren't, to weigh holding them back.
##
## What the monster's face-down cards would do is never forecast: they are
## hidden. A monster card that runs out of life with cards still face down
## heals, and the forecast counts the cards it would reveal (reveals) but
## not what they do. Fatigue, which strikes after the monster's combat, isn't
## part of it.
class_name CombatForecast extends RefCounted

## How many of the monster's face-down cards are expected to be revealed.
## What they do isn't forecast.
var reveals := 0
## True if the monster card is expected to be killed, which wins the game.
## The monster's combat doesn't happen then.
var wins := false
## The cards the monster's direct hits are expected to make the player
## discard, if the player is expected to have no creature left to block
## them (Combat.get_direct_hit_discards()).
var direct_hit_discards := 0

var _shift : Shift.Type
var _areas : Dictionary[Side.Type, PlayArea] = {}
# The creatures expected to be alive on each side, left to right.
var _rows : Dictionary[Side.Type, Array] = {}
# The forecast stats of every creature in play when the forecast was made.
var _stats : Dictionary[Card, CreatureStats] = {}
var _killed : Array[Card] = []
# Every card in play when the forecast was made: the player's, then the
# monster's, left to right, each before the cards attached to it.
var _cards : Array[Card] = []
# The monster's face-down cards, left to right: the order they are revealed
# in (PlayArea.get_next_reveal()).
var _face_down_cards : Array[Card] = []
var _face_down := 0
# For each row reaction previewed, the creatures it was previewed to affect
# (Ability.RowReaction.preview()).
var _previewed : Dictionary[Ability.RowReaction, Array] = {}
# Creatures forecast as if held back (true) or not (false), whatever they
# are (predict()).
var _holds : Dictionary[Card, bool] = {}

# --- Forecast ---

## Forecasts the player's combat and then the monster's, from the board as it
## is now, with each creature in `holds` held back (true) or not (false) in
## place of what it is (Card.held_back), e.g. for the simulator to weigh
## holding them back. Null without a shift token or either play area.
static func predict(holds: Dictionary[Card, bool] = {}) -> CombatForecast:
	var token := ShiftToken.get_shift_token()
	var player := PlayArea.get_for_side(Side.Type.PLAYER)
	var monster := PlayArea.get_for_side(Side.Type.MONSTER)
	if token == null or player == null or monster == null:
		return null
	var forecast := CombatForecast.new(token.shift_type, player, monster)
	forecast._holds = holds
	forecast._fight(Side.Type.PLAYER)
	if not forecast.wins:
		forecast._fight(Side.Type.MONSTER)
		forecast._poison()
	return forecast

func _init(shift: Shift.Type, player: PlayArea, monster: PlayArea) -> void:
	_shift = shift
	_areas = {Side.Type.PLAYER: player, Side.Type.MONSTER: monster}
	for side : Side.Type in _areas:
		var row := _areas[side].get_creatures()
		_rows[side] = row
		for creature in row:
			_stats[creature] = creature.stats.copy()
	for card in monster.get_cards():
		if not card.revealed:
			_face_down_cards.append(card)
	_face_down = _face_down_cards.size()
	for side : Side.Type in [Side.Type.PLAYER, Side.Type.MONSTER]:
		for card in _areas[side].get_cards():
			_cards.append(card)
			_cards.append_array(card.get_attached_cards())

## Every card in play when the forecast was made, both sides, attached
## cards included.
func get_cards() -> Array[Card]:
	return _cards.duplicate()

## What `card` shows for this forecast (CardForecast): a creature's expected
## stats and death, whether a face-down card is expected to be revealed (the
## first `reveals` of them, left to right), and the player creatures expected
## to be left, for Pack amounts.
func get_card_forecast(card: Card) -> CardForecast:
	var result := CardForecast.new()
	result.stats = get_stats(card)
	result.killed = is_killed(card)
	var face_down := _face_down_cards.find(card)
	result.revealed = face_down != -1 and face_down < reveals
	result.creatures = _row(Side.Type.PLAYER).size()
	return result

## The stats `creature` is expected to have once the round's fighting is
## done (a copy: changing it changes nothing), or null if it wasn't a
## creature in play when the forecast was made. A killed creature's are
## those it died with.
func get_stats(creature: Card) -> CreatureStats:
	return _stats.get(creature)

## True if `creature` is expected to be killed.
func is_killed(creature: Card) -> bool:
	return _killed.has(creature)

# --- Combat ---

# `side`'s attacks, as Combat._resolve_attacks() resolves them.
func _fight(side: Side.Type) -> void:
	var other := Side.opposite(side)
	var attackers := Combat.get_attackers(_row(side), _holds)
	var defenders := _row(other)
	if attackers.is_empty():
		return
	if defenders.is_empty():
		if other == Side.Type.PLAYER:
			for attacker in attackers:
				direct_hit_discards += Combat.get_direct_hit_discards(attacker)
		return
	var targets := Combat.get_targets(defenders, other)
	var target_stats : Array[CreatureStats] = []
	for target in targets:
		target_stats.append(_stats[target])
	for attacker in attackers:
		AttackResolver.attack(_stats[attacker], target_stats, AttackResolver.first_alive(target_stats),
				_shift)
	_defeat_depleted(targets, other)
	_defeat_depleted(attackers, side)

# The poison at the end of the monster's combat, as Combat.poison_tick()
# deals it: every creature, then the defeats, monster first.
func _poison() -> void:
	var poisoned := false
	for side in Combat.POISON_ORDER:
		for creature in _row(side):
			if _stats[creature].tick_poison(Combat.POISON_DECAY, _shift) > 0:
				poisoned = true
	if poisoned:
		for side in Combat.POISON_ORDER:
			_defeat_depleted(_row(side), side)

# --- Defeats ---

# Defeats each of `creatures` on `side` that is still alive and has no life
# left, checked one at a time (see the class comment). `creatures` may be the
# row itself, which a kill changes, so it goes through a copy.
func _defeat_depleted(creatures: Array[Card], side: Side.Type) -> void:
	for creature in creatures.duplicate():
		if not is_killed(creature) and _stats[creature].is_depleted():
			_defeat(creature, side)

# As Combat._defeat(): a player creature, or the monster card once no card is
# face down, is killed; else the monster card heals and reveals cards.
func _defeat(creature: Card, side: Side.Type) -> void:
	if side == Side.Type.PLAYER or _face_down == 0:
		_kill(creature, side)
		return
	var revealed := mini(_stats[creature].get_lives_lost(), _face_down)
	reveals += revealed
	_face_down -= revealed
	_stats[creature].heal()

func _kill(creature: Card, side: Side.Type) -> void:
	_killed.append(creature)
	_row(side).erase(creature)
	if side == Side.Type.MONSTER:
		wins = true
	_react_to_leaving(creature, side)

# --- Row reactions ---

# What the board does once `creature` has left `side`'s row (see the class
# comment).
func _react_to_leaving(creature: Card, side: Side.Type) -> void:
	var gone : Array[Card] = [creature]
	gone.append_array(creature.get_attached_cards())
	var creatures := _row(Side.Type.PLAYER).size()
	for alive in _alive_stats():
		for source in gone:
			alive.remove_effects_from(source)
		alive.recount_creatures(creatures)
	for card in _areas[side].get_cards():
		if is_killed(card):
			continue
		for source : Card in [card] + card.get_attached_cards():
			for reaction in source.get_row_reactions():
				if reaction.shift == _shift:
					reaction.preview(_row(side), _stats, creatures, _previewed_for(reaction))

func _alive_stats() -> Array[CreatureStats]:
	var alive : Array[CreatureStats] = []
	for creature in _stats:
		if not is_killed(creature):
			alive.append(_stats[creature])
	return alive

# The creatures `reaction` was previewed to affect so far, which a later
# preview must skip.
func _previewed_for(reaction: Ability.RowReaction) -> Array[int]:
	if not _previewed.has(reaction):
		var affected : Array[int] = []
		_previewed[reaction] = affected
	return _previewed[reaction]

# The creatures expected to be alive on `side`, left to right. The array
# itself, so killing a creature removes it.
func _row(side: Side.Type) -> Array[Card]:
	return _rows[side]
