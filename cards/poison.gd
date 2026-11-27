## Stacks of poison on a card (held by Card), given by a hit from a card with
## on-hit Poison (OnHit, PoisonAbility). Like Brittle and Frail it counts
## only in the shift the hit landed in: at the end of every round of that
## shift the card takes damage equal to that poison (Card.get_poison(),
## Combat.poison_tick()), then loses Combat.POISON_DECAY of those stacks
## (CreatureStats.tick_poison()), so it wears off unless new hits keep it up;
## what is left goes when the card leaves play. A StatModifier so that it
## adds up like one, but it never counts towards a stat (CardEffects).
class_name Poison extends StatModifier
