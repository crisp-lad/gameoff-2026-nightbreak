extends Node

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
