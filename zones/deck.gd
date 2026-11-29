## A Card node is only created for a card when it is drawn (Hand.draw_card()).
## Its order is hidden: the viewer lists its cards by rarity, then by name.
## Above the stack it shows its hand's count, "Hand held/size"
## (show_hand_count(), set by the Hand that draws from it); hidden until then.
class_name Deck extends CardPile

const VIEW_NOTE := "Sorted by rarity, then A-Z. The draw order is hidden."
const HAND_COUNT_FORMAT := "Hand %d/%d"
## The hand count's color while the hand holds more cards than its size.
const OVER_SIZE_COLOR := Color.ORANGE
## The hand count's gap above the stack, which it follows as the stack rises
## (CardPile).
const HAND_COUNT_GAP := 8.0

## False keeps the cards in the order they were given, the last one drawn
## first (shuffle() does nothing): the tutorial (Tutorial) deals a fixed
## deck.
var shuffles := true

# --- Lifecycle ---

func _ready() -> void:
	EventBus.game_started.connect(shuffle)

# --- Lookup ---

## Returns the deck for `p_side`, or null if there is none.
static func get_for_side(p_side: Side.Type) -> Deck:
	return SideNode.find(Deck, p_side) as Deck

# --- Drawing ---

## Shuffles the deck into a random order, then swaps a random CREATURE onto
## the top, so the first turn's draw always holds a creature to play. Does
## only the shuffle if the deck has no creature. Does nothing unless
## `shuffles`.
func shuffle() -> void:
	if not shuffles:
		return
	cards.shuffle()
	var creatures := range(cards.size()).filter(
			func(i: int) -> bool: return cards[i].has_stats())
	if creatures.is_empty():
		return
	var index : int = creatures.pick_random()
	var top := cards.size() - 1
	var creature := cards[index]
	cards[index] = cards[top]
	cards[top] = creature

## Removes the top card and returns it, or returns null if the deck is empty.
func draw_card() -> CardData:
	var card := take_top()
	if card != null:
		EventBus.card_drawn.emit(side, card)
	return card

## Removes the top card and returns it without drawing it (no card_drawn), or
## returns null if the deck is empty. For cards that leave the deck some other
## way (PlayerMillAbility).
func take_top() -> CardData:
	if cards.is_empty():
		return null
	var card : CardData = cards.pop_back()
	_update_count()
	return card

# --- Hand count ---

# Also keeps the hand count above the stack, which rises with the pile.
func _update_count() -> void:
	super()
	if is_node_ready():
		var label := $HandCount as Label
		label.offset_top = _panel.position.y - HAND_COUNT_GAP
		label.offset_bottom = label.offset_top

## Shows "Hand held/limit" above the stack, in OVER_SIZE_COLOR while `held`
## is over `limit`. Called by the hand drawing from this deck (Hand), whose
## _ready can run before this deck's, so the label is looked up here, not
## with @onready.
func show_hand_count(held: int, limit: int) -> void:
	var label := $HandCount as Label
	label.show()
	label.text = HAND_COUNT_FORMAT % [held, limit]
	if held > limit:
		label.add_theme_color_override(&"font_color", OVER_SIZE_COLOR)
	else:
		label.remove_theme_color_override(&"font_color")

# --- Viewing ---

## The cards by rarity, then by name A-Z, so the viewer doesn't give away the
## draw order.
func get_view_cards() -> Array[CardData]:
	return sorted_for_view(cards)

## A copy of `p_cards` by rarity, then by name A-Z: how a deck is shown
## (also the run's deck in GameOverDialog).
static func sorted_for_view(p_cards: Array[CardData]) -> Array[CardData]:
	var shown : Array[CardData] = p_cards.duplicate()
	shown.sort_custom(func(a: CardData, b: CardData) -> bool:
		if a.rarity != b.rarity:
			return a.rarity < b.rarity
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
	return shown

func get_view_note() -> String:
	return VIEW_NOTE
