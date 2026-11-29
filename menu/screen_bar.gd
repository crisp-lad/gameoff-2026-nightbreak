## The bar along the top of a menu screen that shows cards (CardGallery). From
## left to right: Back, the screen's title, the Shift button, the screen's
## own buttons (add_button()), a hint on what a press on a card does, and the
## icon of the screen's ShiftToken. The Shift button and the token's icon
## both toggle the shift; the button says which shift it goes to. Back, or
## Escape, goes back to the main menu (MainMenu).
##
## The token is a Node2D, so it can't sit in the bar itself: it stays where
## the screen's scene put it in the tree, and follows the room the bar keeps
## for it. Its buttons are a window's button height (UiTheme.button_size()),
## tall enough to tap on a phone.
class_name ScreenBar extends HBoxContainer

const SPACING := 32
## Space around a screen's edges and between the bar and the rest
## (add_to()).
const MARGIN := 16
## How large the shift token's icon is drawn, and the room it takes at the
## end of the bar.
const TOKEN_SCALE := 0.5
const TOKEN_ROOM := Vector2(96.0, 64.0)

var back_button : Button
var shift_button : Button

var _shift_token : ShiftToken
var _hint : Label
var _leaving := false

# --- Lifecycle ---

## A bar titled `title_text`, with `hint_text` as its hint, toggling
## `shift_token`.
func _init(title_text: String, hint_text: String, shift_token: ShiftToken) -> void:
	name = "TopBar"
	add_theme_constant_override(&"separation", SPACING)
	_shift_token = shift_token
	back_button = create_button("BackButton", _go_back)
	back_button.text = "Back"
	add_child(back_button)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override(&"font_size", UiTheme.font_size(UiTheme.FontSize.HEADING))
	add_child(title)
	shift_button = create_button("ShiftButton", shift_token.toggle)
	add_child(shift_button)
	_hint = Label.new()
	_hint.text = hint_text
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)
	var token_room := Control.new()
	token_room.custom_minimum_size = TOKEN_ROOM
	token_room.item_rect_changed.connect(func() -> void:
		_shift_token.position = token_room.global_position + token_room.size / 2.0)
	add_child(token_room)
	shift_token.scale = Vector2.ONE * TOKEN_SCALE
	shift_token.pressed.connect(shift_token.toggle)
	EventBus.shifted.connect(_on_shifted)
	_on_shifted(Shift.Type.DAY if shift_token.is_day else Shift.Type.NIGHT)

## Adds a button named `button_name` that calls `on_pressed`, after the
## Shift button and the screen's earlier buttons, and returns it.
func add_button(button_name: String, on_pressed: Callable) -> Button:
	var button := create_button(button_name, on_pressed)
	add_child(button)
	move_child(button, _hint.get_index())
	return button

## Puts this bar along the top of `screen`: adds a column filling it,
## MARGIN from its edges, that holds the bar, and returns the column, which
## the screen's content goes in below the bar.
func add_to(screen: Control) -> VBoxContainer:
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	layout.add_theme_constant_override(&"separation", MARGIN)
	screen.add_child(layout)
	layout.add_child(self)
	return layout

## A new button named `button_name` that calls `on_pressed`, with the
## button sound, tall enough to tap on a phone. For the bar, and the other
## buttons of the screens that use it.
static func create_button(button_name: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.custom_minimum_size.y = UiTheme.button_size().y
	button.pressed.connect(on_pressed)
	Audio.bind_button(button)
	return button

# --- Navigation ---

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()

func _go_back() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(MainMenu.SCENE_PATH)

# --- Shift ---

func _on_shifted(shift: Shift.Type) -> void:
	shift_button.text = "Shift to night" if shift == Shift.Type.DAY else "Shift to day"
