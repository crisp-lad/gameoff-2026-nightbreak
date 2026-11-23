class_name GameResult extends RefCounted

## Shared definitions of how a game can end. Reference as
## GameResult.Type.MONSTER_DEFEATED etc.

## Why the game ended. Each one decides who won (winner()). A new value also
## needs its text in GameOverDialog.MESSAGES.
## - MONSTER_DEFEATED: the monster card was killed with every monster card
##   revealed. The player wins and the run goes on.
## - BOSS_DEFEATED: the same against the boss (Run.is_boss_fight()). The
##   player wins the whole game and the run ends.
## - OUT_OF_CARDS: the player's hand and deck are both empty
##   (Hand.is_out_of_cards()) and no creature of theirs is in play, checked
##   when their turn starts and after fatigue (TurnManager).
enum Type { MONSTER_DEFEATED, OUT_OF_CARDS, BOSS_DEFEATED }

## Returns the side that won a game that ended with `result`.
static func winner(result: Type) -> Side.Type:
	return Side.Type.MONSTER if result == Type.OUT_OF_CARDS else Side.Type.PLAYER

## True if the run goes on after a game that ended with `result`: a win
## against a monster other than the boss.
static func continues_run(result: Type) -> bool:
	return result == Type.MONSTER_DEFEATED
