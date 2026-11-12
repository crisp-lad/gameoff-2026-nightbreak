## Static definition of a monster to play against: the card it always plays
## first, face up, and the deck it plays face down after it. Shared, so it must
## never be changed at runtime; Monster shuffles a copy of the deck.
class_name MonsterData extends Resource

## Played first, revealed, at the left end of the monster's play area. Must be
## a CREATURE (is_valid_starting_card()).
@export var starting_card : CardData
## Shuffled and played face down to the right of the starting card. Only
## MODIFIER and INSTANCE cards (is_valid_deck_card()).
@export var deck : Array[CardData]

## True if `card` can be a monster's starting card: a CREATURE.
static func is_valid_starting_card(card: CardData) -> bool:
	return card != null and card.type == CardData.Type.CREATURE

## True if `card` can be in a monster's deck: a MODIFIER or an INSTANCE.
static func is_valid_deck_card(card: CardData) -> bool:
	return card != null and card.type != CardData.Type.CREATURE
