## Stacks of brittleness on a card (held by Card) for one shift, given by a
## hit in that shift from a card with on-hit Brittle (OnHit, BrittleAbility):
## each stack lowers the card's armor in that shift by 1, never below 0
## (Card.get_armor()). It stays until the card leaves play. A StatModifier so
## that it adds up like one, but it never counts towards a stat
## (CardEffects).
class_name Brittle extends StatModifier
