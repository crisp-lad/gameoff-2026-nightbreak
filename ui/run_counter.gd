## Shows how far the player is in the run: the current fight's number
## (Run.get_fight_number()), and whether it is the boss. It sits in the HUD's
## top-right corner, right-aligned in its rect. Without a run (tests that
## build a game without one) it stays empty.
class_name RunCounter extends Control

const TEXT := "Fight %d"
const BOSS_TEXT := "Fight %d · Boss"
## Font size of the text, on desktop and on a phone (MobileUi).
const FONT_SIZE := 36
const MOBILE_FONT_SIZE := 48

var _label : OutlinedLabel

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = OutlinedLabel.new(MOBILE_FONT_SIZE if MobileUi.enabled else FONT_SIZE)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_label)
	EventBus.game_started.connect(_on_game_started)

# On game start, not in _ready: Game gets the run in its own _ready, after
# its children's.
func _on_game_started() -> void:
	if RunManager.run != null:
		_label.text = describe(RunManager.run)

## How far `run` is, e.g. "Fight 3", or "Fight 11 · Boss". The main menu's
## Continue button says it too.
static func describe(run: Run) -> String:
	return (BOSS_TEXT if run.is_boss_fight() else TEXT) % run.get_fight_number()
