## Base class for side nodes that hold card definitions instead of Card nodes
## (Deck, DiscardPile), shown as one face-down stack: their Panel child, which
## every pile scene must have. Cards drawn from a pile fly out of the stack,
## and discarded cards fly onto it. How many cards the pile holds is shown by
## a count on the stack and by card backs behind it, more of them the more
## cards there are; an empty pile is faded.
class_name CardPile extends SideNode

## Card definitions in this pile. The top card is last. The count shown
## updates when the array is assigned or a subclass changes it through its
## own methods (call _update_count() after changing it in place).
@export var cards : Array[CardData]:
	set(value):
		cards = value
		_update_count()

## Card backs drawn behind the stack: one per card below the top one, up to
## MAX_LAYERS, each LAYER_OFFSET further down and right.
const MAX_LAYERS := 10
const LAYER_OFFSET := Vector2(3.0, 3.0)
const LAYER_BORDER_COLOR := Color(0.0, 0.0, 0.0, 0.6)
const COUNT_FONT_SIZE := 36
## Opacity of the stack while the pile is empty.
const EMPTY_ALPHA := 0.35

# The stack, the size of one card.
@onready var _panel : Control = $Panel

var _count_label : Label

# Connected in _init, not _ready, so a subclass's _ready doesn't need to call
# super() (see SideNode._init).
func _init() -> void:
	super()
	ready.connect(_on_ready)

## Where a card's top-left corner goes to sit on the stack, in global
## coordinates.
func get_global_card_position() -> Vector2:
	return _panel.global_position

## How many card backs are drawn behind the stack.
func get_layer_count() -> int:
	return clampi(cards.size() - 1, 0, MAX_LAYERS)

func _on_ready() -> void:
	_count_label = Label.new()
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count_label.add_theme_font_size_override(&"font_size", COUNT_FONT_SIZE)
	_count_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_count_label.add_theme_constant_override(&"outline_size", 8)
	_panel.add_child(_count_label)
	_update_count()

# Runs before the children draw, so the backs sit behind the stack.
func _draw() -> void:
	for i in range(get_layer_count(), 0, -1):
		var rect := Rect2(_panel.position + LAYER_OFFSET * i, _panel.size)
		draw_rect(rect, Card.BACK_COLOR)
		draw_rect(rect, LAYER_BORDER_COLOR, false, 1.0)

# Shows the number of cards and redraws the backs behind the stack.
func _update_count() -> void:
	if _count_label == null:
		return
	_count_label.text = str(cards.size())
	_panel.modulate.a = EMPTY_ALPHA if cards.is_empty() else 1.0
	queue_redraw()
