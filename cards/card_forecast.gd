## What one card in play shows while a combat forecast is shown
## (Card.show_forecast(), CardFace): made by CombatForecast for every card in
## play, read by the card's face. Plain values, so the card doesn't depend on
## the forecast.
class_name CardForecast extends RefCounted

## The creature's expected stats, shown in place of its own; null for a card
## that isn't a creature, which keeps showing its own.
var stats : CreatureStats
## True if the creature is expected to die: greyed out with a skull.
var killed := false
## True if the face-down card is expected to be revealed: an eye over its
## back. What it does isn't forecast.
var revealed := false
## The player creatures expected to be left, for the amounts counted per
## player creature in the ability text (Pack, Ability.get_face_description()).
var creatures := 0
