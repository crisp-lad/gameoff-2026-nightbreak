## Base class for side nodes that hold card definitions instead of Card nodes
## (Deck, DiscardPile), shown as one face-down stack: their Panel child, which
## every pile scene must have, filled with `back_art`. Cards drawn from a pile fly out of the stack,
## and discarded cards fly onto it. How many cards the pile holds is shown by
## a count in the middle of the stack and by card backs behind it, more of them the more
## cards there are, in the windows' color (UiTheme.WINDOW_COLOR). The
## bottom back stays where the Panel is placed in the scene and the stack
## rises up and left above it, so piles placed side by side line up at
## their bottom card, whatever their sizes. An empty pile is faded. Clicking the stack shows every
## card in the pile in `viewer`, listed by get_view_cards().
class_name CardPile extends SideNode

## Card definitions in this pile. The top card is last. The count shown
## updates when the array is assigned or a subclass changes it through its
## own methods (call _update_count() after changing it in place).
@export var cards : Array[CardData]:
	set(value):
		cards = value
		_update_count()
## Fills the stack like a face-down card's Card.back_art: the player's card
## back, or the monster's on its discard pile. Set in the scene; a plain stack
## if null.
@export var back_art : Texture2D:
	set(value):
		back_art = value
		if is_node_ready():
			_back_art.texture = back_art
## Shows the pile's cards when it is clicked. A fixed pairing set in the game
## scene; without one, clicking does nothing.
@export var viewer : CardViewer
## The viewer's title for this pile, e.g. "Draw Pile". Set in the scene.
@export var view_title : String

## Card backs drawn behind the stack: one per card below the top one, up to
## MAX_LAYERS, each LAYER_OFFSET further down and right. The stack moves up
## and left by the same amount, so the bottom back stays in place.
const MAX_LAYERS := 10
const LAYER_OFFSET := Vector2(3.0, 3.0)
const LAYER_BORDER_COLOR := Color(0.0, 0.0, 0.0, 0.6)
## Opacity of the stack while the pile is empty.
const EMPTY_ALPHA := 0.35
## The viewer's note for a pile shown top card first (get_view_note()).
const TOP_FIRST_NOTE := "Top card first."
## Space between the stack's edge and back_art, leaving its border visible,
## as on a card (card.tscn's Art).
const ART_MARGIN := 3.0

# The stack, the size of one card.
@onready var _panel : Control = $Panel

var _count_label : Label
var _back_art : TextureRect
# Where the Panel is placed in the scene: where the bottom card back sits.
var _base_position : Vector2

# --- Lifecycle ---

# Connected in _init, not _ready, so a subclass's _ready doesn't need to call
# super() (see SideNode._init).
func _init() -> void:
	super()
	ready.connect(_on_ready)

func _on_ready() -> void:
	_base_position = _panel.position
	_count_label = OutlinedLabel.new(UiTheme.FontSize.HEADING)
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# In the middle, over the art: the discard pile's top card shows its
	# text along its edges (CardFace).
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_count_label)
	_back_art = TextureRect.new()
	_back_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(ART_MARGIN))
	_back_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_back_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_art.texture = back_art
	# Under the count.
	_panel.add_child(_back_art)
	_panel.move_child(_back_art, 0)
	_panel.gui_input.connect(_on_panel_input)
	_update_count()

# --- Stack ---

## Where a card's top-left corner goes to sit on the stack, in global
## coordinates.
func get_global_card_position() -> Vector2:
	return _panel.global_position

## How many card backs are drawn behind the stack.
func get_layer_count() -> int:
	return clampi(cards.size() - 1, 0, MAX_LAYERS)

# Runs before the children draw, so the backs sit behind the stack.
func _draw() -> void:
	for i in range(get_layer_count(), 0, -1):
		var rect := Rect2(_panel.position + LAYER_OFFSET * i, _panel.size)
		draw_rect(rect, Color(UiTheme.WINDOW_COLOR, 1.0))
		draw_rect(rect, LAYER_BORDER_COLOR, false, 1.0)

# Shows the number of cards, raises the stack above its backs and redraws
# them.
func _update_count() -> void:
	if _count_label == null:
		return
	_count_label.text = str(cards.size())
	_panel.position = _base_position - LAYER_OFFSET * get_layer_count()
	_panel.modulate.a = EMPTY_ALPHA if cards.is_empty() else 1.0
	queue_redraw()

# --- Viewing ---

## The pile's cards in the order the viewer shows them: the top card first.
## A pile whose order must stay hidden overrides this (Deck).
func get_view_cards() -> Array[CardData]:
	var shown : Array[CardData] = cards.duplicate()
	shown.reverse()
	return shown

## A line the viewer shows above the cards, saying how they are ordered.
func get_view_note() -> String:
	return TOP_FIRST_NOTE

# A left click on the stack shows the pile in its viewer.
func _on_panel_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_panel.accept_event()
	if viewer != null:
		viewer.show_pile(self)
