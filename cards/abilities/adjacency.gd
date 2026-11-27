## Which creatures a neighbour ability reaches. Every neighbour ability
## (AdjacentStatModifierAbility and its kinds, AdjacentGrowingStatAbility and its kinds,
## AdjacentHealAbility) has a `direction` export and asks this class for its
## targets and text, so the neighbour rules stay out of the abilities that
## don't use them. They can't share a base class: each already extends the
## class of its effect (StatModifierAbility, GrowingStatAbility, HealAbility). Only static functions; never
## instantiated.
class_name Adjacency extends RefCounted

## BOTH: the creatures on both sides of the anchor. ALL: every creature in
## the row, the anchor included.
enum Direction { BOTH, ALL }

## The creatures `direction` picks around `anchor` in `row` (the face-up
## creatures of its play area, left to right, Ability.get_row()): its
## neighbours, or every creature in `row`, `anchor` included. None if
## `anchor` isn't in `row`.
static func get_targets(anchor: Card, row: Array[Card], direction: Direction) -> Array[Card]:
	var targets : Array[Card] = []
	var index := row.find(anchor)
	if index == -1:
		return targets
	if direction == Direction.ALL:
		return row.duplicate()
	for target : int in [index - 1, index + 1]:
		if target >= 0 and target < row.size():
			targets.append(row[target])
	return targets

## Names the creatures `direction` picks, for descriptions: an icon
## (AbilityText), e.g. "{sides} +1 {day}" or "{all} Heal".
static func get_text(direction: Direction) -> String:
	return "{all}" if direction == Direction.ALL else "{sides}"

## Names the creatures `direction` picks in words, for explanations
## (Ability.get_explanation()): "the creatures on both sides of it" (of "its
## creature" for `card` played on one, Ability.get_anchor_text()) or "every
## creature in its row".
static func get_targets_text(direction: Direction, card: CardData, shift: Shift.Type) -> String:
	if direction == Direction.ALL:
		return "every creature in its row"
	return "the creatures on both sides of " + Ability.get_anchor_text(card, shift, "it")
