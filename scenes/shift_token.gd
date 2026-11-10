class_name ShiftToken extends Node2D

## The current shift. Change it with shift_to() or toggle() so the change is
## broadcast on EventBus.shifted.
var shift_type : Shift.Type = Shift.Type.DAY

var is_day: bool :
	get():
		return shift_type == Shift.Type.DAY

var is_night: bool :
	get():
		return shift_type == Shift.Type.NIGHT

func _ready() -> void:
	EventBus.game_started.connect(_on_game_started)

func _on_game_started() -> void:
	shift_to(shift_type)

func shift_to(shift: Shift.Type) -> void:
	shift_type = shift
	EventBus.shifted.emit(shift)

func toggle() -> void:
	shift_to(Shift.Type.NIGHT if is_day else Shift.Type.DAY)
