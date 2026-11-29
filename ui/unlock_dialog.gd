## Tells the player what they just unlocked (Progress.take_announcements(),
## announce()), one unlock at a time: each in its own window, the next
## opening when the player closes the last (OK, the close button or Escape),
## in the order they were reached. A window shows the unlock's text in gold
## with a pulsing glow (UiTheme.create_highlight()), and below it the cards
## it holds, in a CardGrid, as large as GRID_SIZE lets them (all six in one
## row). An unlock of a feature alone (the deck builder) shows only its text.
##
## Clicking, right-clicking or long-pressing a card shows it large, with its
## keywords, in `viewer`, while this dialog hides until the viewer closes
## (CardViewer.show_card_from()). The viewer is outside this dialog, so its
## panels are placed on the screen, not inside this window.
##
## GameOverDialog shows it before itself, after the game that reached an
## unlock; MainMenu for unlocks no game over dialog told of (a boss defeat
## rolls the credits instead).
class_name UnlockDialog extends AcceptDialog

## Emitted once the player has closed the last unlock's window.
signal finished

const TITLE := "Unlocked"
## Below the text, when there are cards: how to see one large, by click, or
## by tap on a phone (MobileUi).
const VIEW_HINT := "%s a card to see its description."
## The room the cards take, and the scales they may take in it: an unlock's
## cards in one row, larger on a phone, where the whole dialog
## (UiTheme.frame_rect()) still fits in the viewport.
const GRID_SIZE := Vector2(1400.0, 520.0)
const MIN_CARD_SCALE := 1.0
const MAX_CARD_SCALE := 1.25
const MOBILE_GRID_SIZE := Vector2(1760.0, 560.0)
const MOBILE_MIN_CARD_SCALE := 1.25
const MOBILE_MAX_CARD_SCALE := 1.6
const GRID_PADDING := 16

## Shows a card large when the player clicks or long-presses it. Outside
## this dialog (see the class comment).
var viewer : CardViewer

var _text : Label
var _hint : Label
var _cards : CardGrid
# The unlocks still to show after the shown one, in order.
var _queue : Array[Unlock] = []
# The unlock shown.
var _shown : Unlock

# --- Lifecycle ---

func _ready() -> void:
	title = TITLE
	unresizable = true
	Audio.bind_button(get_ok_button())
	confirmed.connect(_show_next)
	canceled.connect(_show_next)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", UiTheme.SPACING)
	add_child(content)
	# An AcceptDialog lays its child where its own (empty) text would be.
	_text = UiTheme.create_highlight("")
	content.add_child(_text)
	_cards = CardGrid.new()
	_cards.name = "Cards"
	_cards.padding = GRID_PADDING
	_cards.card_clicked.connect(_view)
	_cards.card_viewed.connect(_view)
	content.add_child(_cards)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = VIEW_HINT % ("Tap" if MobileUi.enabled else "Click")
	content.add_child(_hint)

# --- Showing ---

## Tells the player what they unlocked and weren't told of yet, one unlock
## after the other, in a new dialog added to `parent` and returned, or does
## nothing and returns null if there is nothing to tell. They count as told
## from then on. Cards are shown large in `viewer`, or without one in a new
## viewer added to `parent`. `parent` must not be inside a window (see the
## class comment).
static func announce(parent: Node, p_viewer: CardViewer = null) -> UnlockDialog:
	var unlocks := Progress.take_announcements()
	if unlocks.is_empty():
		return null
	var dialog := UnlockDialog.new()
	dialog.name = "UnlockDialog"
	dialog.viewer = p_viewer
	if dialog.viewer == null:
		dialog.viewer = CardViewer.new()
		dialog.viewer.name = "UnlockCardViewer"
		dialog.viewer.unresizable = true
		parent.add_child(dialog.viewer)
	parent.add_child(dialog)
	dialog.show_unlocks(unlocks)
	return dialog

## Shows `unlocks` one after the other (see the class comment).
func show_unlocks(unlocks: Array[Unlock]) -> void:
	_queue = unlocks.duplicate()
	_show_next()

## The unlock shown, or the last one once all were shown.
func get_unlock() -> Unlock:
	return _shown

## How many unlocks are still to come after the one shown.
func get_remaining() -> int:
	return _queue.size()

## The shown unlock's cards, in order.
func get_cards() -> Array[Card]:
	return _cards.get_cards()

# Shows the next unlock, or emits finished if none is left.
func _show_next() -> void:
	if _queue.is_empty():
		finished.emit()
		return
	_shown = _queue.pop_front()
	_text.text = _shown.text
	var cards : Array[Card] = []
	cards.assign(_shown.cards.map(Card.create_for_display))
	_cards.visible = not cards.is_empty()
	_hint.visible = not cards.is_empty()
	if MobileUi.enabled:
		_cards.show_cards(cards, MOBILE_GRID_SIZE, MOBILE_MIN_CARD_SCALE, MOBILE_MAX_CARD_SCALE)
	else:
		_cards.show_cards(cards, GRID_SIZE, MIN_CARD_SCALE, MAX_CARD_SCALE)
	# Shrinks to this unlock's content, which may be smaller than the last's.
	reset_size()
	popup_centered()

func _view(card: Card) -> void:
	viewer.show_card_from(self, card)
