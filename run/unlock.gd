## Something the player unlocks by playing: a feature of the game (`feature`)
## and/or cards (`cards`), once a counter of Progress reaches `threshold`
## (`condition`). One file per unlock in Progress.UNLOCK_DIR; Progress
## checks them, keeps which ones are reached, and the game announces each
## once with its `text` (GameOverDialog, MainMenu).
##
## Its cards stay in the card pool (cards/pool), so the tools, the tests and
## the card gallery still see them, but until it is reached, no new run's
## deck, reward or deck builder offers them (Progress.get_available()). A
## card belongs to one unlock at most.
class_name Unlock extends Resource

## What `threshold` counts (Progress):
## - RUNS_PLAYED: runs lost or won (Progress.runs_played).
## - MONSTERS_DEFEATED: monsters defeated over every run, bosses included.
## - BOSSES_DEFEATED: runs won.
enum Condition { RUNS_PLAYED, MONSTERS_DEFEATED, BOSSES_DEFEATED }
## A part of the game that stays off until its unlock is reached
## (Progress.has_feature()).
## - DECK_BUILDER: the player may build their starting deck (DeckBuilder).
## - FREE_DECK: a built deck may hold any types and any number of copies of
##   a card, not only the random deck's shape (StartingDeck.TYPE_COUNTS) and
##   StartingDeck.MAX_COPIES.
enum Feature { NONE, DECK_BUILDER, FREE_DECK }

## How the condition reads for a locked unlock (get_condition_text()): with
## a threshold of 1, and with more, the threshold in it.
const CONDITION_TEXTS : Dictionary[Condition, String] = {
	Condition.RUNS_PLAYED: "Play a run",
	Condition.MONSTERS_DEFEATED: "Defeat a monster",
	Condition.BOSSES_DEFEATED: "Defeat the boss",
}
const CONDITION_COUNT_TEXTS : Dictionary[Condition, String] = {
	Condition.RUNS_PLAYED: "Play %d runs",
	Condition.MONSTERS_DEFEATED: "Defeat %d monsters",
	Condition.BOSSES_DEFEATED: "Defeat the boss %d times",
}

@export var condition := Condition.RUNS_PLAYED
@export var threshold := 1
@export var feature := Feature.NONE
@export var cards : Array[CardData] = []
## Told to the player once it is reached.
@export_multiline var text := ""

## The unlock's id, saved in Progress: its file's name.
func get_id() -> String:
	return resource_path.get_file().get_basename()

## What the player must do to reach it, e.g. "Play 3 runs".
func get_condition_text() -> String:
	return CONDITION_TEXTS[condition] if threshold == 1 else CONDITION_COUNT_TEXTS[condition] % threshold
