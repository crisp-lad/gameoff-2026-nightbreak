class_name Side extends RefCounted

## Shared player/monster definitions. Reference as Side.Type.PLAYER / Side.Type.MONSTER.

enum Type { PLAYER, MONSTER }

## Returns the other side: MONSTER for PLAYER, PLAYER for MONSTER.
static func opposite(side: Type) -> Type:
	return Type.MONSTER if side == Type.PLAYER else Type.PLAYER
