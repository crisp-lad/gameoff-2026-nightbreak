class_name Shift extends RefCounted

## Shared day/night definitions. Reference as Shift.Type.DAY / Shift.Type.NIGHT.

enum Type { DAY, NIGHT }

## Color that stands for each shift, e.g. in card highlights, the screen
## border (ShiftBorder) and the background tint (ShiftBackground).
const COLORS : Dictionary[Type, Color] = {
	Type.DAY: Color("2e8065ff"),
	Type.NIGHT: Color.NAVY_BLUE,
}

## Which way shadows fall in each shift, as a unit vector: down and left in
## both, away from the sun and the moon at the top right. Card shadows
## (CardMotion) fall along it and the background's light rays
## (ShiftBackground) come from the opposite side, so the two always agree.
const SHADOW_DIRECTIONS : Dictionary[Type, Vector2] = {
	Type.DAY: Vector2(-0.6, 0.8),
	Type.NIGHT: Vector2(-0.6, 0.8),
}

## Returns the other shift: NIGHT for DAY, DAY for NIGHT.
static func opposite(shift: Type) -> Type:
	return Type.NIGHT if shift == Type.DAY else Type.DAY
