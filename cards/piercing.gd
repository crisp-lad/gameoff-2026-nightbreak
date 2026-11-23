## A single piercing on a card (held by Card): in the shift it counts in, the
## card's attacks ignore the defender's armor (Card.get_hit_damage(), Combat).
## Abilities create a new one for each piercing they give, so each can be
## removed on its own, like a StatModifier.
class_name Piercing extends RefCounted
