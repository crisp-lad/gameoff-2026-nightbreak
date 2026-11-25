## Shows the fight's combat log (CombatLog.get_text()) so a player can read
## it, copy it (Copy) or save it to a file (Save to File) for a bug report.
## CombatLogButton opens it during the fight, and GameOverDialog's own one
## (its child) once the game is over. While it is open, new lines are added at the
## end, and it keeps the end in view unless the player has scrolled up.
##
## The text can be selected but not edited. Selecting text by touch is
## awkward on a phone, so there Copy is the way to copy; the dialog is larger
## there too (MobileUi). Copy also selects the whole text, so the browser's
## own copy works where the clipboard can't be set. Save to File downloads a
## .txt file in a web browser (JavaScriptBridge); elsewhere it writes one to
## save_dir and opens that folder.
##
## It closes when the game ends, as CardViewer does: GameOverDialog is
## exclusive too and can't open while another exclusive dialog is.
## Its content (the Text and Status) is built in code, the first time it
## opens (_build_content()): an AcceptDialog lays every child over its own
## dialog_text label, and most games never open it. The game scene is
## reloaded for every fight, and the simulator plays thousands of them; a
## TextEdit and a font built up front for each of the scene's two log windows
## made simulations about 5% slower. The monospace font is built once and
## shared (_font).
class_name CombatLogDialog extends AcceptDialog

const TITLE := "Combat Log"
## The size of the text area: off a phone, about 30 lines; on a phone as
## large as lets the dialog fit in the viewport.
const TEXT_SIZE := Vector2(1400.0, 720.0)
const MOBILE_TEXT_SIZE := Vector2(1760.0, 620.0)
## Fonts tried for the text, in order; columns line up in a monospace font.
## A web browser has none of them and uses the theme's font.
const MONOSPACE_FONTS : PackedStringArray = ["Consolas", "DejaVu Sans Mono", "Menlo", "monospace"]
const COPY_TEXT := "Copy"
const SAVE_TEXT := "Save to File"
const COPY_ACTION := &"copy"
const SAVE_ACTION := &"save"
## The saved file's name, with the date and time it was saved.
const FILE_NAME := "nightbreak_combat_log_%s.txt"
const NOTE_TEXT := "Copy or save this log and send it with your bug report."
const COPIED_TEXT := "Copied %d lines. Paste them into your bug report."
const SAVED_TEXT := "Saved to %s"
const DOWNLOADED_TEXT := "Downloaded %s"
const SAVE_FAILED_TEXT := "Couldn't save the log: %s"

## The log it shows. Set in the scene.
@export var combat_log : CombatLog
## The folder Save to File writes to outside a web browser.
@export var save_dir := "user://combat_logs"

# The monospace font of every log window's text, built the first time one
# opens.
static var _font : SystemFont

# Null until the dialog first opens (_build_content()).
var _text : TextEdit
var _status : Label

# --- Lifecycle ---

# Connected here, not in _ready: every HUD node enters the tree before any of
# them is ready, so it closes before GameOverDialog (connected in its
# _ready) opens on the same signal.
func _enter_tree() -> void:
	if not EventBus.game_ended.is_connected(_on_game_ended):
		EventBus.game_ended.connect(_on_game_ended)

func _ready() -> void:
	title = TITLE
	ok_button_text = "Close"
	add_button(COPY_TEXT, false, COPY_ACTION)
	add_button(SAVE_TEXT, false, SAVE_ACTION)
	custom_action.connect(_on_custom_action)
	if combat_log != null:
		combat_log.line_added.connect(_on_line_added)

# Builds the content, once: the first time the dialog opens.
func _build_content() -> void:
	if _text != null:
		return
	var content := VBoxContainer.new()
	content.name = "Content"
	add_child(content)
	_text = TextEdit.new()
	_text.name = "Text"
	_text.editable = false
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size = MOBILE_TEXT_SIZE if MobileUi.enabled else TEXT_SIZE
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = MONOSPACE_FONTS
	_text.add_theme_font_override(&"font", _font)
	content.add_child(_text)
	_status = Label.new()
	_status.name = "Status"
	content.add_child(_status)

# --- Showing ---

## Opens the dialog, centered, with the whole log so far, scrolled to its end.
func open() -> void:
	_build_content()
	_text.text = combat_log.get_text() if combat_log != null else ""
	_status.text = NOTE_TEXT
	popup_centered()
	_scroll_to_end.call_deferred()

## The log text shown; empty before the dialog first opens.
func get_shown_text() -> String:
	return _text.text if _text != null else ""

## The line under the text: what to do with the log, or what Copy or Save to
## File just did; empty before the dialog first opens.
func get_status_text() -> String:
	return _status.text if _status != null else ""

func _on_game_ended(_result: GameResult.Type) -> void:
	hide()

func _on_line_added(line: String) -> void:
	if not visible:
		return
	var scroll := _text.get_v_scroll_bar()
	var at_end := scroll.value + scroll.page >= scroll.max_value - 1.0
	var last := _text.get_line_count() - 1
	_text.insert_text("\n" + line, last, _text.get_line(last).length())
	if at_end:
		_scroll_to_end.call_deferred()

func _scroll_to_end() -> void:
	_text.scroll_vertical = _text.get_v_scroll_bar().max_value

# --- Copying and saving ---

func _on_custom_action(action: StringName) -> void:
	match action:
		COPY_ACTION:
			copy_to_clipboard()
		SAVE_ACTION:
			var path := save_to_file()
			if not path.is_empty() and not OS.has_feature("web"):
				OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))

## Puts the whole log on the clipboard, where there is one (not with
## --headless), and selects it. Only once the dialog has opened (Copy).
func copy_to_clipboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(_text.text)
	_text.select_all()
	_status.text = COPIED_TEXT % _text.get_line_count()

## Saves the whole log to a .txt file: a download in a web browser, else a
## file in save_dir. Returns its path (in a browser, its name), or "" if it
## couldn't be written. Only once the dialog has opened (Save to File).
func save_to_file() -> String:
	var file_name := FILE_NAME % Time.get_datetime_string_from_system().replace(":", "-")
	var bytes := _text.text.to_utf8_buffer()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(bytes, file_name, "text/plain")
		_status.text = DOWNLOADED_TEXT % file_name
		return file_name
	DirAccess.make_dir_recursive_absolute(save_dir)
	var path := save_dir.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_status.text = SAVE_FAILED_TEXT % error_string(FileAccess.get_open_error())
		return ""
	file.store_buffer(bytes)
	file.close()
	_status.text = SAVED_TEXT % ProjectSettings.globalize_path(path)
	return path
