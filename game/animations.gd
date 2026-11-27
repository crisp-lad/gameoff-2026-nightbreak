## The switch for every animation in the game. While `enabled` is false,
## animations are skipped: tweens take no time, pauses don't wait and purely
## visual effects (e.g. damage numbers, the revealed card display) don't play,
## so the game logic runs as fast as it can. The simulation (tools/) turns
## them off. Every new animation goes through duration() or wait(), or checks
## `enabled` itself.
class_name Animations extends RefCounted

## False skips every animation. Global: whoever turns it off turns it back on.
static var enabled := true

## `seconds`, or 0 while animations are off.
static func duration(seconds: float) -> float:
	return seconds if enabled else 0.0

## A coroutine: waits `seconds` on `node`'s tree, or returns right away while
## animations are off. The wait stops while the tree is paused (PauseMenu),
## as tweens bound to a node do.
static func wait(node: Node, seconds: float) -> void:
	if enabled and seconds > 0.0:
		await node.get_tree().create_timer(seconds, false).timeout
