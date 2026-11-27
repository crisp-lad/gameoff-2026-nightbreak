## The rules of one attack, on CreatureStats rather than cards, so the same
## code resolves a real attack (Combat, on the cards' own stats, as each
## lunge lands) and a forecast one (on copies, CreatureStats.copy()). How an
## attack works is described in Combat's class comment: armor, pierce,
## spilling down the row, on-hit statuses and thorns. Combat decides who
## attacks and who is targeted, and plays, logs and announces the hits this
## returns.
class_name AttackResolver extends RefCounted

## The index of the first of `targets` with life left, or of the last one if
## none has: a hit on it is lost past its life. An attack starts there.
static func first_alive(targets: Array[CreatureStats]) -> int:
	for i in targets.size():
		if not targets[i].is_depleted():
			return i
	return targets.size() - 1

## Resolves `attacker`'s attack in `shift` on targets[index], changing the
## stats of the attacker and the targets it reaches: each hit's damage, the
## statuses of the attacker's on-hit effects, and the target's thorns on the
## attacker. Unless it is the last target, damage past a target's remaining
## life spills over to the next one as a hit of its own. Returns the hits in
## order, the first on targets[index].
static func attack(attacker: CreatureStats, targets: Array[CreatureStats], index: int,
		shift: Shift.Type) -> Array[Hit]:
	var hits : Array[Hit] = []
	var damage := attacker.get_damage(shift)
	var pierce := attacker.get_pierce(shift)
	while true:
		var target := targets[index]
		var hit := Hit.new()
		hit.target = index
		hit.damage = damage
		hit.pierce = pierce
		hit.spilled = not hits.is_empty()
		# Before the hit's own statuses, which don't change it (e.g. Brittle).
		hit.armor = target.get_armor(shift)
		hit.amount = target.get_hit_damage(damage, shift, pierce)
		for on_hit in attacker.get_on_hit(shift):
			target.add_status(on_hit, shift)
		if index + 1 < targets.size():
			hit.spill = maxi(0, hit.amount - maxi(0, target.get_life()))
		target.take_damage(hit.amount - hit.spill)
		hit.target_life = target.get_life()
		hit.thorns = target.get_thorns(shift)
		if hit.thorns > 0:
			attacker.take_damage(hit.thorns)
		hit.attacker_life = attacker.get_life()
		hits.append(hit)
		if hit.spill <= 0:
			break
		index += 1
		damage = hit.spill
	return hits

## One hit of an attack (attack()), with the numbers that went into it.
class Hit extends RefCounted:
	## The index of the target hit, in attack()'s `targets`.
	var target := 0
	## The damage the hit came with: the attacker's, or what spilled on.
	var damage := 0
	## The target's armor before the hit, and how much of it the attack
	## ignored at most (the attacker's pierce, 0 for none).
	var armor := 0
	var pierce := 0
	## The damage the hit did, armor applied, of which `spill` went on to the
	## next target.
	var amount := 0
	var spill := 0
	## True for every hit after the first: damage spilled on.
	var spilled := false
	## The target's thorns, dealt back to the attacker (0 for none).
	var thorns := 0
	## The target's and the attacker's remaining life after this hit.
	var target_life := 0
	var attacker_life := 0

	## The damage the target took: the hit's damage less what spilled on.
	func get_taken() -> int:
		return amount - spill
