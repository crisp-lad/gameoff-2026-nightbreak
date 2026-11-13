class_name GameResult extends RefCounted

## Shared definitions of how a game can end. Reference as
## GameResult.Type.MONSTER_DEFEATED etc.

## Why the game ended. Each one decides who won (winner()). A new value also
## needs its text in GameOverDialog.MESSAGES.
## - MONSTER_DEFEATED: the monster card was killed with every monster card
##   revealed. The player wins.
## - NO_CARDS_IN_HAND: the player's turn started with no card in hand to play.
## - NO_CREATURES: the monster attacked while the player had no creature in
##   play to hit, so it hit the player directly.
enum Type { MONSTER_DEFEATED, NO_CARDS_IN_HAND, NO_CREATURES }

## Returns the side that won a game that ended with `result`.
static func winner(result: Type) -> Side.Type:
	return Side.Type.PLAYER if result == Type.MONSTER_DEFEATED else Side.Type.MONSTER
