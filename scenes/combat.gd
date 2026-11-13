## Resolves the attacks at the end of a turn (TurnManager.end_turn()), one hit
## at a time with an animation and a pause after each, so the player can follow
## them. Every face-up CREATURE on the side whose turn ends hits every face-up
## CREATURE on the other side for its damage in the current shift
## (Card.get_damage()). With one monster card, that means every player card
## hits the monster card, and the monster card hits every player card.
## Defenders are checked once every hit is done, so damage past a card's life
## still counts:
## - A player card with no life left is discarded.
## - A monster card with no life left is fully healed, and the monster reveals
##   one face-down card for each full life's worth of damage it took (twice its
##   life reveals two), left to right. Each is first shown large in the middle
##   of the screen (RevealDisplay), then triggers its ability.
##   If every card was already revealed, the monster card is discarded
##   instead, which wins the game (TurnManager).
## A card discarded this way emits EventBus.killed for its side.
## If the other side has no creature to hit, each attacker lunges at its empty
## play area instead and the side is hit directly (resolve() returns true);
## for the player that loses the game (TurnManager).
## Cards that survive are healed when the next turn starts (PlayArea).
class_name Combat extends Node

## How far an attacker lunges, as a fraction of the distance to its target.
const LUNGE_REACH := 0.6
## Tint a hit card flashes, and the color of the damage number.
const HIT_COLOR := Color(1.0, 0.3, 0.3)
## Horizontal offsets a hit card shakes through, ending back in place.
const SHAKE_OFFSETS : Array[float] = [10.0, -10.0, 5.0, 0.0]
const DAMAGE_FONT_SIZE := 40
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
## Shows each revealed card large before it triggers. Set in the scene.
## Without one, cards are revealed in place.
@export var reveal_display : RevealDisplay

# --- Resolution ---

## Resolves `side`'s attacks on the other side's cards. A coroutine: await it
## to continue once every hit and its consequences have played. Returns true
## if `side` had creatures to attack with but the other side had none to hit,
## so the other side was hit directly. Does nothing (and returns false)
## without a shift token, since the shift decides each card's damage and life.
func resolve(side: Side.Type) -> bool:
	var token := ShiftToken.get_shift_token()
	var attacking := PlayArea.get_for_side(side)
	var defending := PlayArea.get_for_side(Side.opposite(side))
	if token == null or attacking == null or defending == null:
		return false
	var shift := token.shift_type
	var attackers := attacking.get_creatures()
	if attackers.is_empty():
		return false
	var defenders := defending.get_creatures()
	if defenders.is_empty():
		for attacker in attackers:
			await _attack_directly(attacker, defending)
		return true
	for attacker in attackers:
		for defender in defenders:
			await _attack(attacker, defender, shift)
	for defender in defenders:
		if defender.is_depleted(shift):
			await _defeat(defender, defending, shift)
	return false

func _attack(attacker: Card, target: Card, shift: Shift.Type) -> void:
	await _lunge(attacker, target.global_position, _hit.bind(attacker, target, shift))

# Lunges at the middle of `play_area`, which has no creature to hit.
func _attack_directly(attacker: Card, play_area: PlayArea) -> void:
	var target := play_area.get_global_center() - attacker.size / 2.0
	await _lunge(attacker, target, EventBus.hit.emit.bind(play_area.side))

func _hit(attacker: Card, target: Card, shift: Shift.Type) -> void:
	var amount := attacker.get_damage(shift)
	target.take_damage(amount)
	EventBus.hit.emit((target.get_parent() as PlayArea).side)
	_play_hit_effect(target, amount)

# The player loses a defeated card. The monster card instead heals and the
# monster reveals cards: one per full life's worth of damage taken, so the
# damage is read before healing. Once the monster has no face-down card left,
# its card is lost like a player's.
func _defeat(card: Card, play_area: PlayArea, shift: Shift.Type) -> void:
	if play_area.side == Side.Type.PLAYER or not play_area.has_face_down_card():
		card.discard()
		EventBus.killed.emit(play_area.side)
		return
	var life := card.get_max_life(shift)
	@warning_ignore("integer_division")
	var reveals := card.damage_taken / life if life > 0 else 1
	card.heal()
	for i in reveals:
		var revealed := play_area.place_next_reveal()
		if revealed == null:
			return
		if reveal_display != null:
			await reveal_display.show_card(revealed)
		revealed.revealed = true
		await _pause()

# --- Animation ---

# Lunges `attacker` towards `target` (where its top-left corner would be on
# the target, in global coordinates) and back, calls `on_hit` at the far end,
# then pauses. While animations are off (Animations), only calls `on_hit`.
func _lunge(attacker: Card, target: Vector2, on_hit: Callable) -> void:
	if not Animations.enabled:
		on_hit.call()
		return
	var start := attacker.position
	var play_area := attacker.get_parent() as PlayArea
	var reach := (play_area.to_local(target) - start) * LUNGE_REACH
	var z := attacker.z_index
	attacker.z_index = Card.MOVING_Z_INDEX
	var half := lunge_duration / 2.0
	var tween := attacker.create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(attacker, "position", start + reach, half).set_ease(Tween.EASE_IN)
	tween.tween_callback(on_hit)
	tween.tween_property(attacker, "position", start, half).set_ease(Tween.EASE_OUT)
	await tween.finished
	attacker.z_index = z
	await _pause()

# Flashes and shakes `target` and floats its damage number up from it. Not
# awaited: the attack continues while it plays. Skipped while animations are
# off (Animations).
func _play_hit_effect(target: Card, amount: int) -> void:
	if not Animations.enabled:
		return
	target.modulate = HIT_COLOR
	target.create_tween().tween_property(target, "modulate", Color.WHITE, hit_duration)
	var shake := target.create_tween()
	var start_x := target.position.x
	for offset in SHAKE_OFFSETS:
		shake.tween_property(target, "position:x", start_x + offset, hit_duration / SHAKE_OFFSETS.size())

	var label := OutlinedLabel.new(DAMAGE_FONT_SIZE)
	label.text = "-%d" % amount
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = target.size.x
	label.position.y = target.size.y / 3.0
	label.add_theme_color_override(&"font_color", HIT_COLOR)
	target.add_child(label)
	var fade := label.create_tween().set_parallel()
	fade.tween_property(label, "position:y", label.position.y - DAMAGE_RISE, hit_duration * 2.0)
	fade.tween_property(label, "modulate:a", 0.0, hit_duration * 2.0).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(label.queue_free)

func _pause() -> void:
	await Animations.wait(self, pause)
