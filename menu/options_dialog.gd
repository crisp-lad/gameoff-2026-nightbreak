## The options, opened from the main menu (MainMenu). A placeholder: its
## controls show the options planned, but don't change or save anything yet,
## and come back to their defaults each time the menu opens.
##
## Its content is built in code: an AcceptDialog lays every child over its
## own dialog_text label. On a phone (MobileUi) the phone theme enlarges its
## text and buttons, and the sliders take MOBILE_SLIDER_SIZE, so they can be
## dragged by touch.
class_name OptionsDialog extends AcceptDialog

const TITLE := "Options"
const OK_TEXT := "Done"
const NOTE_TEXT := "These options don't do anything yet."
## The volume sliders' range and starting value, in percent.
const VOLUME_DEFAULT := 80.0
const ANIMATION_SPEEDS : Array[String] = ["Slow", "Normal", "Fast"]
const ANIMATION_SPEED_DEFAULT := 1
const SLIDER_SIZE := Vector2(480.0, 40.0)
const MOBILE_SLIDER_SIZE := Vector2(720.0, 90.0)
const SPACING := 24

func _ready() -> void:
	title = TITLE
	ok_button_text = OK_TEXT
	Audio.bind_button(get_ok_button())
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", SPACING)
	add_child(content)
	var grid := GridContainer.new()
	grid.name = "Options"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", SPACING)
	grid.add_theme_constant_override(&"v_separation", SPACING)
	content.add_child(grid)
	_add_row(grid, "Music volume", _new_slider("MusicVolume"))
	_add_row(grid, "Sound effects volume", _new_slider("SfxVolume"))
	var fullscreen := CheckButton.new()
	fullscreen.name = "Fullscreen"
	_add_row(grid, "Fullscreen", fullscreen)
	var speed := OptionButton.new()
	speed.name = "AnimationSpeed"
	for speed_name in ANIMATION_SPEEDS:
		speed.add_item(speed_name)
	speed.select(ANIMATION_SPEED_DEFAULT)
	_add_row(grid, "Animation speed", speed)
	var note := Label.new()
	note.name = "Note"
	note.text = NOTE_TEXT
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(note)

# Adds `control` to `grid` after a label saying `text`.
func _add_row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(control)

func _new_slider(slider_name: String) -> HSlider:
	var slider := HSlider.new()
	slider.name = slider_name
	slider.value = VOLUME_DEFAULT
	slider.custom_minimum_size = MOBILE_SLIDER_SIZE if MobileUi.enabled else SLIDER_SIZE
	return slider
