class_name Monster extends Node2D

## Which monster this is: its starting card and its deck. Set in the scene.
@export var data : MonsterData
## Where the monster plays its cards. Set in the scene.
@export var play_area : PlayArea
## Ends the monster's turns. Set in the scene. Without one, the monster never
## ends its turn.
@export var turn_manager : TurnManager

# --- Lifecycle ---

func _ready() -> void:
	EventBus.game_started.connect(play_starting_cards)
	EventBus.turn_started.connect(_on_turn_started)

# --- Starting cards ---

## Plays `data`'s starting card face up, then every card of its deck in a
## random order, face down, to its right. Face-down cards don't trigger their
## abilities until they are revealed (Card.revealed); a revealed card is
## attached to the starting card, so its effects always go on it
## (PlayArea.reveal_next()). Runs on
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
			play_area.play_new_card(card, false)
		else:
			push_error("Monster: deck cards must be MODIFIER or INSTANCE, not played: %s" % _describe(card))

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
