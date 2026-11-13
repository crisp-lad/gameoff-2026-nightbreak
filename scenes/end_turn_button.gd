## Ends the player's turn when pressed. Enabled only while the player's turn
## can end (TurnManager.can_end_turn()): disabled outside it, while its combat
## resolves, and until the player has played a card. Clicking it while it
## waits for a card shows a notice saying so. On a phone (MobileUi) it and
## the notice are larger, so they can be tapped and read.
class_name EndTurnButton extends Button

const NOTICE_TEXT := "Play at least one card before ending your turn."
const NOTICE_WIDTH := 520.0
const NOTICE_FONT_SIZE := 22
const MOBILE_NOTICE_WIDTH := 760.0
const MOBILE_NOTICE_FONT_SIZE := 32
## Seconds the notice fades out over, after notice_duration.
const NOTICE_FADE := 0.5

## Set in the scene.
@export var turn_manager : TurnManager
## Seconds the notice stays fully visible.
@export var notice_duration : float = 2.0
## The button's position and size on a phone (MobileUi), where it must be
## big enough to tap. Set in the scene.
@export var mobile_rect : Rect2

# Shown above the button when it is clicked while the player still has to
# play a card.
var _notice : Label
var _notice_tween : Tween

# --- Lifecycle ---

func _ready() -> void:
	if MobileUi.enabled:
		position = mobile_rect.position
		size = mobile_rect.size
	# Disabled until the player's first turn starts.
	disabled = true
	_notice = _make_notice()
	add_child(_notice)
	EventBus.turn_started.connect(_queue_refresh.unbind(1))
	# Not deferred: once a turn ends it can't be ended again, so the button
	# is disabled before anyone can click it twice.
	EventBus.turn_ended.connect(_refresh.unbind(1))
	EventBus.card_played.connect(_queue_refresh.unbind(2))
	pressed.connect(_on_pressed)
	# A disabled button doesn't emit `pressed` but still gets mouse input.
	gui_input.connect(_on_gui_input)

# --- Button ---

# Deferred, so it runs after every listener of the event: the hand only draws
# its cards on turn_started, and whether the player must play a card depends
# on them.
func _queue_refresh() -> void:
	_refresh.call_deferred()

func _refresh() -> void:
	disabled = turn_manager == null or not turn_manager.can_end_turn(Side.Type.PLAYER)
	if not disabled:
		_hide_notice()

func _on_pressed() -> void:
	turn_manager.end_turn(Side.Type.PLAYER)

# --- Notice ---

## Shows NOTICE_TEXT above the button, then fades it out.
func show_notice() -> void:
	_hide_notice()
	_notice.visible = true
	_notice_tween = _notice.create_tween()
	_notice_tween.tween_interval(notice_duration)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, NOTICE_FADE)
	_notice_tween.tween_callback(_hide_notice)

func is_notice_visible() -> bool:
	return _notice.visible

func _on_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if turn_manager != null and turn_manager.must_play_card(Side.Type.PLAYER):
		show_notice()

func _hide_notice() -> void:
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.visible = false
	_notice.modulate.a = 1.0

# A label above the button, right-aligned with it (the button is near the
# right edge of the screen), white with a dark outline so it reads on
# any background. Hidden until show_notice().
func _make_notice() -> Label:
	var width := MOBILE_NOTICE_WIDTH if MobileUi.enabled else NOTICE_WIDTH
	var font_size := MOBILE_NOTICE_FONT_SIZE if MobileUi.enabled else NOTICE_FONT_SIZE
	var label := Label.new()
	label.text = NOTICE_TEXT
	label.visible = false
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = width
	label.position = Vector2(size.x - width, -font_size * 2.0)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	return label
