## The options, opened from the main menu (MainMenu) and the pause menu
## (PauseMenu, which builds one in code): music and sound effects
## volume, fullscreen and animation speed (Settings). Each control shows the
## current setting when the dialog opens, and applies its change at once
## (Settings.apply()), so the player hears and sees it while choosing.
## Releasing the sound effects slider plays a sound at the new volume. The
## options are saved when the dialog closes (Settings.save()).
##
## Its content is built in code: an AcceptDialog lays every child over its
## own dialog_text label. On a phone (MobileUi) the phone theme enlarges its
## text and buttons, the sliders take MOBILE_SLIDER_SIZE, and every control
## is at least MOBILE_ROW_HEIGHT tall (the fullscreen switch's whole row
## takes the tap), so they can be used by touch.
##
## Where the game can't go fullscreen (Fullscreen.supported is false, e.g. an
## iPhone), the fullscreen switch is replaced by a hint (FULLSCREEN_HINT).
class_name OptionsDialog extends AcceptDialog

const TITLE := "Options"
const OK_TEXT := "Done"
## The names of Settings.AnimationSpeed's values, in order.
const ANIMATION_SPEEDS : Array[String] = ["Slow", "Normal", "Fast"]
const SLIDER_SIZE := Vector2(480.0, 40.0)
const MOBILE_ROW_HEIGHT := 90.0
const MOBILE_SLIDER_SIZE := Vector2(720.0, MOBILE_ROW_HEIGHT)
const SPACING := 24
## Shown instead of the fullscreen switch where the game can't go fullscreen
## (Fullscreen.supported), mostly iPhones, whose browsers only allow it for
## video. Safari can still hide its own toolbar.
const FULLSCREEN_HINT := "Not available in this browser. In Safari, tap the page menu (aA) and choose Hide Toolbar."

var _music : HSlider
var _sfx : HSlider
var _fullscreen : CheckButton
var _speed : OptionButton

# --- Lifecycle ---

func _ready() -> void:
	title = TITLE
	ok_button_text = OK_TEXT
	Audio.bind_button(get_ok_button())
	_build_content()
	about_to_popup.connect(_show_settings)
	visibility_changed.connect(_on_visibility_changed)

func _build_content() -> void:
	var grid := GridContainer.new()
	grid.name = "Options"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", SPACING)
	grid.add_theme_constant_override(&"v_separation", SPACING)
	add_child(grid)
	_music = _new_slider("MusicVolume")
	_music.value_changed.connect(func(value: float) -> void:
		Settings.music_volume = value / _music.max_value
		Settings.apply())
	_add_row(grid, "Music volume", _music)
	_sfx = _new_slider("SfxVolume")
	_sfx.value_changed.connect(func(value: float) -> void:
		Settings.sfx_volume = value / _sfx.max_value
		Settings.apply())
	_sfx.drag_ended.connect(func(_changed: bool) -> void: Audio.play_sfx(Audio.Sfx.BUTTON))
	_add_row(grid, "Sound effects volume", _sfx)
	_add_row(grid, "Fullscreen", _new_fullscreen_control())
	_speed = OptionButton.new()
	_speed.name = "AnimationSpeed"
	for speed_name in ANIMATION_SPEEDS:
		_speed.add_item(speed_name)
	_speed.item_selected.connect(func(index: int) -> void:
		Settings.animation_speed = index as Settings.AnimationSpeed
		Settings.apply())
	_add_row(grid, "Animation speed", _speed)

# Adds `control` to `grid` after a label saying `text`.
func _add_row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if MobileUi.enabled:
		control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, MOBILE_ROW_HEIGHT)
	grid.add_child(control)

func _new_slider(slider_name: String) -> HSlider:
	var slider := HSlider.new()
	slider.name = slider_name
	slider.custom_minimum_size = MOBILE_SLIDER_SIZE if MobileUi.enabled else SLIDER_SIZE
	return slider

# The fullscreen switch, or where the game can't go fullscreen
# (Fullscreen.supported), a hint as wide as a slider.
func _new_fullscreen_control() -> Control:
	if not Fullscreen.supported:
		var hint := Label.new()
		hint.name = "FullscreenHint"
		hint.text = FULLSCREEN_HINT
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = (MOBILE_SLIDER_SIZE if MobileUi.enabled else SLIDER_SIZE).x
		return hint
	_fullscreen = CheckButton.new()
	_fullscreen.name = "Fullscreen"
	_fullscreen.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		Fullscreen.set_on(on))
	return _fullscreen

# --- Settings ---

# Shows the current settings, without signals, so showing them applies
# nothing. The fullscreen switch shows the window (Fullscreen.is_on()),
# which the player may have left another way, without changing what the
# player wants (Settings.fullscreen).
func _show_settings() -> void:
	_music.set_value_no_signal(Settings.music_volume * _music.max_value)
	_sfx.set_value_no_signal(Settings.sfx_volume * _sfx.max_value)
	if _fullscreen != null:
		_fullscreen.set_pressed_no_signal(Fullscreen.is_on())
	_speed.select(Settings.animation_speed)

func _on_visibility_changed() -> void:
	if not visible:
		Settings.save()
