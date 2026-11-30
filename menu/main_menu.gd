## The game's main scene, the first thing the player sees.
## - Continue resumes the saved run (RunManager.resume_saved_run()) and says
##   which fight it is on (RunCounter.describe()). It is disabled while there
##   is no saved run, or the save can't be used (RunManager.read_save()).
## - New Game starts a new run (RunManager.open_new_run()): it opens the
##   game, or the deck builder once it is unlocked (DeckBuilder). If that
##   abandons a saved run, `new_game_dialog` asks first.
## - Continue then opens the game (RunManager.open_game()).
## - Tutorial opens the tutorial (Tutorial.open()), which never touches the
##   saved run, so it needs no question.
## - Until the player has seen the tutorial (Settings.tutorial_seen), New
##   Game first suggests it (`tutorial_dialog`): Play Tutorial opens it,
##   Skip goes on with the new game and doesn't suggest it again. Closing
##   the question does neither.
## - Cards opens the card gallery (CardGallery), every card and monster to
##   look through.
## - Options opens `options_dialog`, Credits rolls the credits (Credits).
## - While it first shows, ShaderWarmup compiles the game's shaders out of
##   sight, so the first fight doesn't stutter in a browser.
## - Behind the title and buttons, creature cards and the monsters fought
##   drift down and slowly turn over (FallingCards).
##
## As the first scene, it loads the player's saved options (Settings).
## It also tells the player what they unlocked that no game over dialog told
## them yet (`unlock_dialog`, UnlockDialog.announce()), e.g. after the boss's
## defeat, which rolls the credits instead.
##
## The tools and tests never show it: they run as `-s` scripts, which never
## load the main scene, and add the game scene themselves
## (Simulation.GAME_SCENE, GameTest.add_game()).
##
## Its buttons and title are large enough to read and tap on a phone too
## (MobileUi), so they have no separate phone sizes. The pause menu
## (PauseMenu) uses the same buttons (style_button()).
class_name MainMenu extends Control

const SCENE_PATH := "res://menu/main_menu.tscn"
## The New Game button's text, which every other button that starts a new
## run shows too: after a loss (GameOverDialog), in the pause menu
## (PauseMenu), and the deck builder's question (DeckBuilder).
const NEW_GAME_TEXT := "New Game"
const CONTINUE_TEXT := "Continue (%s)"
const ABANDON_TEXT := "Start a new run? Your current run (%s) will be lost."
const TUTORIAL_QUESTION := "The tutorial walks you through a fight and explains the game as you play. Play it first?"
const BUTTON_SIZE := Vector2(560.0, 100.0)
const BUTTON_FONT_SIZE := 44
## How much more opaque the menu's buttons are than the theme's (0.6, and
## 0.3 while disabled), so they stand out over the falling cards
## (FallingCards). Each state keeps its own shade.
const BUTTON_OPACITY_SCALE := 1.6
## The button states whose background BUTTON_OPACITY_SCALE applies to.
const BUTTON_STATES : Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

## Set in the scene.
@export var continue_button : Button
@export var new_game_button : Button
@export var tutorial_button : Button
@export var gallery_button : Button
@export var options_button : Button
@export var credits_button : Button
@export var options_dialog : OptionsDialog
@export var new_game_dialog : ConfirmationDialog
@export var tutorial_dialog : ConfirmationDialog
## Says what the player unlocked (see the class comment), null while there
## was nothing to tell. Built in _ready().
var unlock_dialog : UnlockDialog

# Runs when the scene is created, before any of its UI is set up.
func _init() -> void:
	UiTheme.apply()
	Settings.load_saved()

func _ready() -> void:
	ShaderWarmup.add_to(self)
	Audio.play_music(Audio.Music.MAIN)
	for button : Button in [continue_button, new_game_button, tutorial_button, gallery_button, options_button,
			credits_button]:
		style_button(button)
	for dialog : ConfirmationDialog in [new_game_dialog, tutorial_dialog]:
		for button : Button in [dialog.get_ok_button(), dialog.get_cancel_button()]:
			Audio.bind_button(button)
	tutorial_dialog.dialog_text = TUTORIAL_QUESTION
	var save := RunManager.read_save()
	continue_button.disabled = save == null
	if save != null:
		continue_button.text = CONTINUE_TEXT % RunCounter.describe(save.run)
		new_game_dialog.dialog_text = ABANDON_TEXT % RunCounter.describe(save.run)
	continue_button.pressed.connect(_continue_run)
	new_game_button.pressed.connect(_on_new_game_pressed)
	tutorial_button.pressed.connect(_open_tutorial)
	tutorial_dialog.confirmed.connect(_open_tutorial)
	tutorial_dialog.get_cancel_button().pressed.connect(_skip_tutorial)
	gallery_button.pressed.connect(func() -> void: CardGallery.open(get_tree()))
	options_button.pressed.connect(options_dialog.popup_centered)
	credits_button.pressed.connect(func() -> void: Credits.roll(get_tree(), false))
	new_game_dialog.confirmed.connect(RunManager.open_new_run)
	(new_game_button if continue_button.disabled else continue_button).grab_focus()
	unlock_dialog = UnlockDialog.announce(self)

## Gives `button` the menu's size, text size and more opaque background
## (BUTTON_OPACITY_SCALE), and its sound. The background is the theme's for
## each state, so a phone's padding stays.
static func style_button(button: Button) -> void:
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override(&"font_size", BUTTON_FONT_SIZE)
	for state in BUTTON_STATES:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if style != null:
			style.bg_color.a = minf(style.bg_color.a * BUTTON_OPACITY_SCALE, 1.0)
			button.add_theme_stylebox_override(state, style)
	Audio.bind_button(button)

func _continue_run() -> void:
	if RunManager.resume_saved_run():
		RunManager.open_game()

# Suggests the tutorial first if the player hasn't seen it, then asks first
# if a saved run would be abandoned (Continue is enabled).
func _on_new_game_pressed() -> void:
	if not Settings.tutorial_seen:
		tutorial_dialog.popup_centered()
	elif continue_button.disabled:
		RunManager.open_new_run()
	else:
		new_game_dialog.popup_centered()

func _open_tutorial() -> void:
	Tutorial.open(get_tree())

# Not suggested again; the new game goes on. The question closes first, as
# only one can be open at a time.
func _skip_tutorial() -> void:
	tutorial_dialog.hide()
	Settings.tutorial_seen = true
	Settings.save()
	_on_new_game_pressed()
