class_name GameResult extends RefCounted

## Shared definitions of how a game can end. Reference as
## GameResult.Type.MONSTER_DEFEATED etc.

## Why the game ended. Each one decides who won (winner()). A new value also
## needs its text in GameOverDialog.MESSAGES.
## - MONSTER_DEFEATED: the monster card was killed with every monster card
##   revealed. The player wins.
## - OUT_OF_CARDS: the player's turn started with both their hand and deck
##   empty (Hand.is_out_of_cards()) and no creature of theirs in play.
enum Type { MONSTER_DEFEATED, OUT_OF_CARDS }

## Returns the side that won a game that ended with `result`.
static func winner(result: Type) -> Side.Type:
	return Side.Type.PLAYER if result == Type.MONSTER_DEFEATED else Side.Type.MONSTER
