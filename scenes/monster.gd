class_name Monster extends Node2D

## Which monster this is: its starting card and its deck. Set in the scene.
@export var data : MonsterData
## Where the monster plays its cards. Set in the scene.
@export var play_area : PlayArea
## Ends the monster's turns. Set in the scene. Without one, the monster never
## ends its turn.
@export var turn_manager : TurnManager

## Icon shown on the monster's starting card instead of the CREATURE icon, so
## it stands out as the monster itself (Card.icon_override).
const STARTING_CARD_ICON : Texture2D = preload("res://assets/monster_card.svg")
## Shown on the starting card instead once none of the monster's cards is face
## down: the next time it runs out of life, it is killed and the player wins
## (Combat).
const LAST_LIFE_ICON : Texture2D = preload("res://assets/monster_card_last_life.svg")
## Shown on the monster's face-down cards (Card.back_icon).
const CARD_BACK_ICON : Texture2D = preload("res://assets/monster_card_back.svg")

# --- Lifecycle ---

func _ready() -> void:
	EventBus.game_started.connect(play_starting_cards)
	EventBus.turn_started.connect(_on_turn_started)

# --- Starting cards ---

## Plays `data`'s starting card face up, then every card of its deck in a
## random order, face down (showing CARD_BACK_ICON), to its right. Face-down
## cards don't trigger their abilities until they are revealed
## (Card.revealed); a revealed card is attached to the starting card, so its
## effects always go on it (PlayArea.place_next_reveal()). Runs on
## EventBus.game_started, so every card is in play before the first turn
## starts. The monster has no Deck node: it plays its whole deck at once.
## A card of the wrong type (see MonsterData) is an error and isn't played.
func play_starting_cards() -> void:
	if data == null or play_area == null:
		return
	if MonsterData.is_valid_starting_card(data.starting_card):
		play_area.play_new_card(data.starting_card, true)
	else:
		push_error("Monster: the starting card must be a CREATURE, not played: %s" % _describe(data.starting_card))
	# A copy, because MonsterData is shared and must not change.
	var cards : Array[CardData] = []
	cards.assign(data.deck)
	cards.shuffle()
	for card in cards:
		if MonsterData.is_valid_deck_card(card):
			var face_down := play_area.play_new_card(card, false)
			face_down.back_icon = CARD_BACK_ICON
			face_down.turned_face_up.connect(_update_starting_card_icon)
		else:
			push_error("Monster: deck cards must be MODIFIER or INSTANCE, not played: %s" % _describe(card))
	_update_starting_card_icon()

# Shows STARTING_CARD_ICON on the starting card while any card is face down,
# and LAST_LIFE_ICON once none is. Runs once the cards are played and every
# time one is revealed. The starting card is found as the monster's only
# creature (its deck holds none, see MonsterData), not kept.
func _update_starting_card_icon() -> void:
	var creatures := play_area.get_creatures()
	if creatures.is_empty():
		return
	creatures[0].icon_override = STARTING_CARD_ICON if play_area.has_face_down_card() else LAST_LIFE_ICON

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
