## The credits: the game's title and the people and tools behind it
## (SECTIONS) roll up the screen from below at SCROLL_SPEED, then the game
## goes back to the main menu (MainMenu). The Back button or Escape goes back
## at once. They roll from the main menu's Credits button, and after the boss
## is defeated (RunManager.win_run()), when they start with the victory
## message (`after_victory`).
##
## The roll is built in code from SECTIONS, so adding a name is one line.
## Its text is large enough to read on a phone too (MobileUi).
class_name Credits extends Control

const SCENE_PATH := "res://menu/credits.tscn"
const TITLE := "Nightbreak"
const VICTORY_TITLE := "Victory"
## Each heading and the lines under it, in order. Entries in [brackets] are
## placeholders, to be filled in.
const SECTIONS : Dictionary[String, Array] = {
	"Game Design": ["[Name]"],
	"Programming": ["[Name]"],
	"Card Art": ["[Name]"],
	"Music": ["[Name or source]"],
	"Sound Effects": ["[Name or source]"],
	"Playtesting": ["[Name]", "[Name]", "[Name]"],
	"Fonts": [
		"Alegreya, by Huerta Tipográfica",
		"Cormorant Garamond, by Christian Thalmann",
		"Bokor, by Danh Hong",
		"Grenze Gotisch, by Omnibus-Type",
		"Pirata One, by Rodrigo Fuenzalida and Nicolás Massi",
		"Licensed under the SIL Open Font License",
	],
	"Made with": ["Godot Engine (godotengine.org/license)"],
	"Special Thanks": ["[Name]"],
	"Thank you for playing": [],
}
const TITLE_FONT : Font = preload("res://assets/fonts/title/PirataOne-Regular.ttf")
const TITLE_FONT_SIZE := 140
const HEADING_FONT_SIZE := 56
const LINE_FONT_SIZE := 40
const HEADING_COLOR := Color(0.95, 0.8, 0.5)
## Space between the sections, and between a heading and its lines.
const SECTION_SPACING := 72
const LINE_SPACING := 12
## How fast the roll moves up, in pixels per second.
const SCROLL_SPEED := 90.0
## How long the screen stays empty after the roll, before the main menu.
const END_PAUSE := 1.0

## Set in the scene.
@export var back_button : HudButton

## Whether the credits roll after the boss was defeated: the roll then starts
## with the victory message. Set before the scene is added (roll()).
var after_victory := false

var _roll : VBoxContainer
var _leaving := false

# --- Lifecycle ---

# Runs when the scene is created, before any of its UI is set up.
func _init() -> void:
	MobileUi.apply_theme()

func _ready() -> void:
	back_button.pressed.connect(_go_back)
	_build_roll()
	_start_roll()

# --- Roll ---

## Rolls the credits, in place of the current scene.
static func roll(tree: SceneTree, p_after_victory: bool) -> void:
	var credits := (load(SCENE_PATH) as PackedScene).instantiate() as Credits
	credits.after_victory = p_after_victory
	tree.change_scene_to_node(credits)

## The roll of text that moves up the screen.
func get_roll() -> Control:
	return _roll

func _build_roll() -> void:
	_roll = VBoxContainer.new()
	_roll.name = "Roll"
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_theme_constant_override(&"separation", LINE_SPACING)
	add_child(_roll)
	# Under the Back button, so the roll never covers it.
	move_child(_roll, back_button.get_index())
	if after_victory:
		_add_label(VICTORY_TITLE, TITLE_FONT_SIZE, TITLE_FONT)
		_add_label(GameOverDialog.MESSAGES[GameResult.Type.BOSS_DEFEATED], HEADING_FONT_SIZE)
		_add_spacer()
	_add_label(TITLE, TITLE_FONT_SIZE, TITLE_FONT)
	for heading in SECTIONS:
		_add_spacer()
		_add_label(heading, HEADING_FONT_SIZE, null, HEADING_COLOR)
		for line : String in SECTIONS[heading]:
			_add_label(line, LINE_FONT_SIZE)
	_roll.size = Vector2(size.x, _roll.get_combined_minimum_size().y)

func _add_label(text: String, font_size: int, font: Font = null, color := Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if font != null:
		label.add_theme_font_override(&"font", font)
	_roll.add_child(label)

func _add_spacer() -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = SECTION_SPACING - LINE_SPACING * 2
	_roll.add_child(spacer)

# Moves the roll from just below the screen to just above it, then goes back
# to the main menu.
func _start_roll() -> void:
	_roll.position.y = size.y
	var distance := size.y + _roll.size.y
	var tween := create_tween()
	tween.tween_property(_roll, ^"position:y", -_roll.size.y, Animations.duration(distance / SCROLL_SPEED))
	tween.tween_interval(Animations.duration(END_PAUSE))
	tween.finished.connect(_go_back)

# --- Leaving ---

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()

func _go_back() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(MainMenu.SCENE_PATH)
