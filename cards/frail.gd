## Stacks of frailty on a card (held by Card) for one shift, given by a hit in
## that shift from a card with on-hit Frail (OnHit, FrailAbility): each stack
## lowers the damage the card deals in that shift by 1, never below 0, but
## not its armor (Card.get_damage()). It stays until the card leaves play. A
## StatModifier so that it adds up like one, but it never counts towards a
## stat (CardEffects).
class_name Frail extends StatModifier
