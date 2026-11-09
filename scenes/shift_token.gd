extends Node2D

var shift_type : Shift.Type

var is_day: bool :
	get():
		return shift_type == Shift.Type.DAY

var is_night: bool :
	get():
		return shift_type == Shift.Type.NIGHT
