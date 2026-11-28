extends Node

## Autoload: the global hub for game-flow events. Signals announce things that
## happened; they are not commands to a particular node. An event that can
## happen to either side is one signal with a `side` parameter, not a
## player/monster pair.

signal game_started
## The game is over, for the reason `result` (GameResult.winner() says who
## won). Nothing more is played after it.
signal game_ended(result: GameResult.Type)

signal turn_started(side: Side.Type)
signal turn_ended(side: Side.Type)
signal phase_ended(side: Side.Type)
signal card_drawn(side: Side.Type, card: CardData)
signal card_played(side: Side.Type, card: CardData)
signal card_discarded(side: Side.Type, card: CardData)
signal hit(side: Side.Type)
signal killed(side: Side.Type)

signal shifted(shift: Shift.Type)
## The player held `card`, a creature of `side`, back from attacking or let it
## attack again (PlayArea.set_held_back(), Card.held_back).
signal hold_changed(side: Side.Type, card: CardData)
## The actions the player's input may take changed (PlayerActions).
signal player_actions_changed

## A line for the combat log (CombatLog), emitted by the code that did
## something, with the details the other signals don't carry (who hit whom,
## for how much). Name cards with CombatLog.name_of(), which keeps face-down
## cards hidden.
signal logged(text: String)
