class_name Shift extends RefCounted

## Shared day/night definitions. Reference as Shift.Type.DAY / Shift.Type.NIGHT.

enum Type { DAY, NIGHT }

## Color that stands for each shift, e.g. in card highlights, the screen
## border (ShiftBorder) and the background tint (ShiftBackground).
const COLORS : Dictionary[Type, Color] = {
	Type.DAY: Color("2e8065ff"),
	Type.NIGHT: Color.NAVY_BLUE,
}

## Returns the other shift: NIGHT for DAY, DAY for NIGHT.
static func opposite(shift: Type) -> Type:
	return Type.NIGHT if shift == Type.DAY else Type.DAY
