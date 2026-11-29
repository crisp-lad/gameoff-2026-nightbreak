## The monster: plays its cards on game start (play_starting_cards()) and
## ends its turns straight away. It has no picture of its own: it is its
## starting card, in its play area.
class_name Monster extends Node2D

## Which monster this is: its starting card and its deck. Set in the scene.
@export var data : MonsterData
## Where the monster plays its cards. Set in the scene.
@export var play_area : PlayArea
## Ends the monster's turns. Set in the scene. Without one, the monster never
## ends its turn.
@export var turn_manager : TurnManager

## The glow around the starting card (Card.glow_color) once none of the
## monster's cards is face down: the next time it runs out of life, it is
## killed and the player wins (Combat).
const LAST_LIFE_GLOW := Color(1.0, 0.1, 0.1)
## Shown on the monster's starting card when it has no art of its own
## (Card.default_art).
const STARTING_CARD_ART : Texture2D = preload("res://assets/cards/art/generic_monster.png")
## How much larger the starting card is drawn than the other cards, so it
## stands out as the monster itself. PlayArea lays it out at that size.
const STARTING_CARD_SCALE := 1.1
## The starting card's z_index, so it is drawn over its deck's cards where a
## long row (a boss's) overlaps them: child order alone would draw the card
## to its right on top. Below Card.MOVING_Z_INDEX, so a card flying or
## lunging is still drawn over it, and the hand and HUD have their own
## canvas layers above it.
const STARTING_CARD_Z_INDEX := 1
## Shown on the monster's face-down cards (Card.back_art).
const CARD_BACK_ART : Texture2D = preload("res://assets/cards/art/monster_deck.png")

# --- Lifecycle ---

func _ready() -> void:
	EventBus.game_started.connect(play_starting_cards)
	EventBus.turn_started.connect(_on_turn_started)

# --- Starting cards ---

## Plays `data`'s starting card face up, STARTING_CARD_SCALE times as large
## and drawn over the rest of the row (STARTING_CARD_Z_INDEX),
## in CardFace.MONSTER_STARTING_COLOR (Card.type_color_override) with its
## art's light and dark swapped (Card.invert_art), then every card of its deck in a
## random order, face down (showing CARD_BACK_ART), to its right, with
## their art swapped like the starting card's once revealed. Face-down
## cards don't trigger their abilities until they are revealed
## (Card.revealed); a revealed card stays in its place in the row, but its
## effects go on the starting card (PlayArea.get_next_reveal(),
## Card.get_ability_anchor()). A revealed INSTANCE stays too, used up
## (Card.stays_when_resolved), so the monster has no discard pile. Runs on
## EventBus.game_started, so every card is in play before the first turn
## starts. The monster has no Deck node: it plays its whole deck at once.
## A card of the wrong type, or with a player-only ability (see MonsterData),
## is an error and isn't played.
func play_starting_cards() -> void:
	if data == null or play_area == null:
		return
	if MonsterData.is_valid_starting_card(data.starting_card):
		var starting := play_area.play_new_card(data.starting_card, true)
		starting.default_art = STARTING_CARD_ART
		starting.type_color_override = CardFace.MONSTER_STARTING_COLOR
		starting.invert_art = true
		starting.scale = Vector2.ONE * STARTING_CARD_SCALE
		starting.z_index = STARTING_CARD_Z_INDEX
	else:
		push_error("Monster: the starting card must be a CREATURE with no player-only ability, not played: %s" % _describe(data.starting_card))
	# A copy, because MonsterData is shared and must not change.
	var cards : Array[CardData] = []
	cards.assign(data.deck)
	cards.shuffle()
	for card in cards:
		if MonsterData.is_valid_deck_card(card):
			var face_down := play_area.play_new_card(card, false)
			face_down.back_art = CARD_BACK_ART
			face_down.invert_art = true
			face_down.stays_when_resolved = true
			face_down.turned_face_up.connect(_update_last_life_glow)
		else:
			push_error("Monster: deck cards must be MODIFIER or INSTANCE with no player-only ability, not played: %s" % _describe(card))
	_update_last_life_glow()

# Gives the starting card LAST_LIFE_GLOW once no card is face down. Runs once
# the cards are played and every time one is revealed. The starting card is found as the monster's only
# creature (its deck holds none, see MonsterData), not kept.
func _update_last_life_glow() -> void:
	var creatures := play_area.get_creatures()
	if creatures.is_empty():
		return
	creatures[0].glow_color = Color.TRANSPARENT if play_area.has_face_down_card() else LAST_LIFE_GLOW

# Names `card` in an error message: its file, or its type if it has none.
static func _describe(card: CardData) -> String:
	if card == null:
		return "none"
	if not card.resource_path.is_empty():
		return card.resource_path
	return CardData.Type.keys()[card.type]

# --- Turns ---

# The monster has nothing to do on its turn yet, so it ends it straight away;
# its cards attack as the turn ends (Combat). Deferred, so every listener gets
# turn_started before the turn ends.
func _on_turn_started(side: Side.Type) -> void:
	if side == Side.Type.MONSTER and turn_manager != null:
		turn_manager.end_turn.call_deferred(Side.Type.MONSTER)
