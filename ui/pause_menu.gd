## The pause menu, opened during a fight by PauseButton (or Escape). While it
## is open the whole game is paused (SceneTree.paused): turns, combat and
## every animation stop where they are (Animations.wait() pauses too), and
## only this menu and its windows run (PROCESS_MODE_ALWAYS), with the music
## and sounds (Audio). The tree is unpaused whenever the menu closes or
## leaves the tree with the game scene, so every way out unpauses. Opening
## and closing it play their sounds (Audio.Sfx.OPEN_MENU, CLOSE_MENU).
##
## Its buttons:
## - Resume closes it, as Escape does (AcceptDialog).
## - Options opens the options (OptionsDialog), over this menu.
## - Retry Fight asks first, then starts this fight again from the beginning,
##   with the same deck and the same draws (RunManager.retry_fight()), as
##   the game over dialog's button of the same name does after a loss.
## - Restart Run asks first, naming the fight it is on, with the main menu's
##   New Game question (MainMenu.ABANDON_TEXT), then starts a new run
##   (RunManager.open_new_run(): a random one, or the deck builder once it
##   is unlocked).
## - Quit to Menu asks first, then goes back to the main menu (MainMenu). The
##   run stays saved as it was when this fight started, so Continue starts
##   this fight again (RunManager).
## In the tutorial (RunManager.tutorial), Restart Tutorial replaces Retry
## Fight and Restart Run and starts the tutorial again straight away, and
## Quit to Menu asks with TUTORIAL_QUIT_QUESTION: the saved run is never
## touched there.
## The options and the questions are this dialog's own children: it is
## exclusive, and only a window inside it can open over it.
##
## Its content is built in code the first time it opens (_build_content()),
## as CombatLogDialog's is: most games never open it, and the simulator
## plays thousands of them. Its buttons are the main menu's
## (MainMenu.style_button()), large enough to read and tap on a phone too.
class_name PauseMenu extends AcceptDialog

const TITLE := "Paused"
const RESUME_TEXT := "Resume"
const OPTIONS_TEXT := "Options"
const RESTART_TEXT := "Restart Run"
const QUIT_TEXT := "Quit to Menu"
const RETRY_QUESTION := "Start this fight again from the beginning? Its progress so far will be lost."
const QUIT_QUESTION := "Quit to the main menu? This fight's progress will be lost: Continue starts it again."
const RESTART_TUTORIAL_TEXT := "Restart Tutorial"
const TUTORIAL_QUIT_QUESTION := "Quit the tutorial and go back to the main menu?"
const SPACING := 24

# Null until the menu first opens (_build_content()).
var _buttons : VBoxContainer
var _options : OptionsDialog
var _retry_dialog : ConfirmationDialog
var _restart_dialog : ConfirmationDialog
var _quit_dialog : ConfirmationDialog

# --- Lifecycle ---

func _ready() -> void:
	title = TITLE
	process_mode = Node.PROCESS_MODE_ALWAYS
	unresizable = true
	visibility_changed.connect(_on_visibility_changed)

func _exit_tree() -> void:
	get_tree().paused = false

# Builds the content, once: the first time the menu opens.
func _build_content() -> void:
	if _buttons != null:
		return
	# The buttons replace the dialog's own OK button.
	get_ok_button().hide()
	_buttons = VBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.add_theme_constant_override(&"separation", SPACING)
	add_child(_buttons)
	_options = OptionsDialog.new()
	_options.name = "OptionsDialog"
	_options.unresizable = true
	add_child(_options)
	_retry_dialog = _add_question("RetryDialog", GameOverDialog.RETRY_TEXT, RunManager.retry_fight)
	_retry_dialog.dialog_text = RETRY_QUESTION
	_restart_dialog = _add_question("RestartDialog", RESTART_TEXT, RunManager.open_new_run)
	_quit_dialog = _add_question("QuitDialog", QUIT_TEXT, _quit)
	_quit_dialog.dialog_text = TUTORIAL_QUIT_QUESTION if RunManager.tutorial else QUIT_QUESTION
	_add_button("ResumeButton", RESUME_TEXT, hide)
	_add_button("OptionsButton", OPTIONS_TEXT, _options.popup_centered)
	if RunManager.tutorial:
		_add_button("RestartButton", RESTART_TUTORIAL_TEXT, get_tree().reload_current_scene)
	else:
		_add_button("RetryButton", GameOverDialog.RETRY_TEXT, _retry_dialog.popup_centered)
		_add_button("RestartButton", RESTART_TEXT, _ask_restart)
	_add_button("QuitButton", QUIT_TEXT, _quit_dialog.popup_centered)

func _add_button(button_name: String, text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.name = button_name
	button.text = text
	MainMenu.style_button(button)
	button.pressed.connect(on_pressed)
	_buttons.add_child(button)

# Adds a question titled `dialog_title` that calls `on_confirmed` when the
# player confirms it.
func _add_question(dialog_name: String, dialog_title: String, on_confirmed: Callable) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.name = dialog_name
	dialog.title = dialog_title
	dialog.unresizable = true
	for button : Button in [dialog.get_ok_button(), dialog.get_cancel_button()]:
		Audio.bind_button(button)
	dialog.confirmed.connect(on_confirmed)
	add_child(dialog)
	return dialog

# --- Showing ---

## Opens the menu, centered, and pauses the game.
func open() -> void:
	_build_content()
	popup_centered()
	(_buttons.get_child(0) as Button).grab_focus()

## The menu's button that says `text` (RESUME_TEXT, ...), or null before the
## menu first opens. For tests and the game driver.
func get_button(text: String) -> Button:
	if _buttons == null:
		return null
	for button : Button in _buttons.get_children():
		if button.text == text:
			return button
	return null

## The options and the questions, or null before the menu first opens.
func get_options() -> OptionsDialog:
	return _options

func get_retry_dialog() -> ConfirmationDialog:
	return _retry_dialog

func get_restart_dialog() -> ConfirmationDialog:
	return _restart_dialog

func get_quit_dialog() -> ConfirmationDialog:
	return _quit_dialog

# Pauses or unpauses the game, with the menu's open or close sound.
func _on_visibility_changed() -> void:
	if is_inside_tree():
		get_tree().paused = visible
		Audio.play_sfx(Audio.Sfx.OPEN_MENU if visible else Audio.Sfx.CLOSE_MENU)

# --- Leaving ---

func _ask_restart() -> void:
	_restart_dialog.dialog_text = MainMenu.ABANDON_TEXT % RunCounter.describe(RunManager.get_run())
	_restart_dialog.popup_centered()

func _quit() -> void:
	get_tree().change_scene_to_file(MainMenu.SCENE_PATH)
