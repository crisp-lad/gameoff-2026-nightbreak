## What the tutorial (Tutorial) deals and says: the player's deck in the
## order it is drawn (DECK), the monster (MONSTER), and the windows that walk
## the player through the fight (steps()).
##
## The fight goes the same way every time, because nothing in it is left to
## chance or to the player: the deck isn't shuffled, the hand holds one card
## for most of it (Tutorial.HAND_SIZE), so each turn has exactly one card to
## play, and every action the current step doesn't ask for is locked
## (PlayerActions). The rest the cards are picked for:
## - The monster has one face-down card, so the order of its cards can't
##   change, and neither side's cards do anything random.
## - Where the player places a creature in the row doesn't matter, and every
##   modifier and instance comes when any creature will do.
## - The monster deals 2 damage in the day, which Dawn Sentry's Frail
##   lowers to 1 for the rest of the fight, and 1 at night. Each of its
##   attacks deals at least 1, so the player's leftmost creature loses a
##   life every round: Dawn Sentry is hit in the first round and dies in
##   the second, so the player sees a creature take damage and die. Ogre
##   (3 life) then lasts until the fifth round, and the card left in hand
##   after the discard is a creature, so there is always a creature for the
##   cards that go on one, whether the player keeps Ogre held back or lets
##   it attack. The monster is weak enough (5 life) that the player can't
##   lose playing the cards the steps ask for; tests/test_tutorial.gd plays
##   the fight through both ways and checks it is won.
## - The texts name only what is sure to have happened (in the first round,
##   the numbers too); when the player may
##   pick (which creature to hold back, which card to discard), they say
##   what to do rather than what was done.
class_name TutorialScript extends RefCounted

const MONSTER : MonsterData = preload("res://tutorial/tutorial_monster.tres")
## The player's cards, the first one drawn first. After the steps, the last
## ones play the fight out.
const DECK : Array[CardData] = [
	preload("res://cards/pool/dawn_sentry.tres"),
	preload("res://cards/pool/whetstone.tres"),
	preload("res://cards/pool/ogre.tres"),
	preload("res://cards/pool/fortify.tres"),
	preload("res://cards/pool/ward_charm.tres"),
	preload("res://cards/pool/fen_stalker.tres"),
	preload("res://cards/pool/sharpen.tres"),
	preload("res://cards/pool/cinder_runner.tres"),
]

const Trigger := TutorialStep.Trigger
const Target := TutorialStep.Target
const Place := TutorialStep.Place
const PLAY := PlayerActions.Action.PLAY
const DISCARD := PlayerActions.Action.DISCARD
const HOLD_BACK := PlayerActions.Action.HOLD_BACK
const END_TURN := PlayerActions.Action.END_TURN
const PLAYER := Side.Type.PLAYER

## The tutorial's run: DECK against MONSTER, with no reward cards to offer.
## The Deck draws its last card first, so the run's deck is DECK reversed.
static func new_run() -> Run:
	var deck := DECK.duplicate()
	deck.reverse()
	return Run.new(deck, [MONSTER])

## The steps, in the order they show. A step waits for its trigger only once
## the one before it has shown, except a step shown at any time
## (TutorialStep.at_any_time()), which shows the first time its trigger
## happens.
static func steps() -> Array[TutorialStep]:
	var long_press := "Long-press" if MobileUi.enabled else "Right-click"
	var clicking := "tapping" if MobileUi.enabled else "clicking"
	var click := "Tap" if MobileUi.enabled else "Click"
	return [
		# --- Round 1, day: a creature ---
		TutorialStep.new(Trigger.GAME_STARTED, "Welcome to Nightbreak",
				"You're fighting a monster. The big card on the left of the top row is the monster"
				+ " itself, and the card next to it is one of its cards, still hidden. Your creatures"
				+ " fight in the row below.") \
				.at(Target.MONSTER_ROW, Place.BOTTOM),
		TutorialStep.new(Trigger.NEXT, "Day and night",
				"The sun on this token means it's day. Each round the game shifts between day and"
				+ " night, and every card works differently in each. The number is the round.") \
				.at(Target.SHIFT_TOKEN, Place.BOTTOM),
		TutorialStep.new(Trigger.TURN_STARTED, "Your first card",
				"You drew Dawn Sentry, a creature card. A card's top row is for the day, its bottom row"
				+ " for the night. In the day the top stat, with the sword, is the damage it deals,"
				+ " and the bottom one, with the shield, is its armor, which lowers the damage of each"
				+ " attack on it. At night they swap. The heart is its life.", PLAYER) \
				.at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.NEXT, "Abilities",
				"Next to each stat is that shift's ability. The top one works in the day, the bottom"
				+ " one at night. %s Dawn Sentry to read it in detail. The panels beside it explain"
				% long_press + " every keyword and icon on it.") \
				.until(Trigger.CARD_VIEWED).at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.VIEWER_CLOSED, "Your first move",
				"You can read any card this way: in your hand, in play, or in a card pile by %s it." % clicking
				+ " Now drag Dawn Sentry into your row.") \
				.allow([PLAY]).until(Trigger.CARD_PLAYED).at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.CARD_PLAYED, "In play",
				"Dawn Sentry's day ability is now on. Its hits make the target Frail, which lowers"
				+ " its damage in the day. End your turn. Each of your creatures attacks the"
				+ " monster.") \
				.allow([END_TURN]).until(Trigger.TURN_ENDED, PLAYER).at(Target.END_TURN, Place.TOP),
		TutorialStep.new(Trigger.TURN_STARTED, "Combat",
				"Dawn Sentry hit the monster for 1. Its 2 damage less the monster's 1 armor. Its"
				+ " Frail also lowered the monster's damage in the day from 2 to 1, for the rest of"
				+ " the fight.\n\nNow the monster attacks your leftmost creature.", Side.Type.MONSTER) \
				.at(Target.MONSTER_CARD, Place.BOTTOM).shown_after(0.0),
		TutorialStep.new(Trigger.HIT, "Taking hits",
				"The monster hit Dawn Sentry for 1. Its 1 damage is less than Dawn Sentry's 2"
				+ " armor, but a hit always deals at least 1. Damage stays and cards don't heal"
				+ " between turns, so Dawn Sentry has 1 life left.", PLAYER) \
				.at(Target.PLAYER_ROW, Place.TOP),
		TutorialStep.new(Trigger.SHIFTED, "Night falls",
				"The round is over, and the game shifts to night. Now the bottom stats deal damage"
				+ " and the top ones are armor, and the night abilities take over. Dawn Sentry"
				+ " flashed as its Pierce turned on, which ignores some of the target's armor.",
				Shift.Type.NIGHT) \
				.at(Target.SHIFT_TOKEN, Place.BOTTOM),
		# --- Round 2, night: a modifier ---
		TutorialStep.new(Trigger.TURN_STARTED, "Modifiers",
				"Whetstone is a modifier card. Drop it on one of your creatures. It attaches to that creature"
				+ " and adds its abilities to it while it's still alive.", PLAYER) \
				.allow([PLAY]).until(Trigger.CARD_PLAYED).at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.CARD_PLAYED, "Thorns",
				"At night Whetstone gives thorns. Each attack on its creature deals that much damage"
				+ " back to the attacker. End your turn.") \
				.allow([END_TURN]).until(Trigger.TURN_ENDED, PLAYER).at(Target.END_TURN, Place.TOP),
		TutorialStep.new(Trigger.KILLED, "Fallen",
				"The monster hit Dawn Sentry again, and its life ran out. It died, and went to your"
				+ " discard pile with Whetstone. Whetstone's thorns still hit the monster back for"
				+ " 1 first.", PLAYER) \
				.at(Target.DISCARD_PILE, Place.TOP),
		# --- Round 3, day: a new creature ---
		TutorialStep.new(Trigger.TURN_STARTED, "Your row",
				"Another creature card, Ogre, to take Dawn Sentry's place. The monster always attacks"
				+ " your leftmost creature, and damage past that creature's life goes on to the next"
				+ " one. Where you put your creatures decides who takes the hits.", PLAYER) \
				.allow([PLAY]).until(Trigger.CARD_PLAYED).at(Target.PLAYER_ROW, Place.TOP),
		TutorialStep.new(Trigger.CARD_PLAYED, "Brittle",
				"Ogre's hits make the target Brittle in the day, which lowers its armor. End your"
				+ " turn.") \
				.allow([END_TURN]).until(Trigger.TURN_ENDED, PLAYER).at(Target.END_TURN, Place.TOP),
		# --- Round 4, night: an instance that shifts ---
		TutorialStep.new(Trigger.TURN_STARTED, "Instances",
				"Fortify is an instance card. It does what it says for the shift it's played in, but only once,"
				+ " then goes to your discard pile. At night it brings back the day. Play it on a"
				+ " creature.", PLAYER) \
				.allow([PLAY]).until(Trigger.CARD_PLAYED).at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.CARD_PLAYED, "Day again",
				"Every card switched to its day stats and abilities. Not sure what will happen? %s" % click
				+ " the shift token to see the forecast of this round's combats.") \
				.until(Trigger.FORECAST_SHOWN).at(Target.SHIFT_TOKEN, Place.BOTTOM),
		TutorialStep.new(Trigger.FORECAST_SHOWN, "The forecast",
				"Each card now shows the stats and life it's expected to have once both sides have"
				+ " attacked. A skull marks a creature expected to die.") \
				.at(Target.PLAYER_ROW, Place.BOTTOM),
		TutorialStep.new(Trigger.NEXT, "Holding back",
				"The monster's thorns hurt every creature that attacks it. %s a creature to hold" % click
				+ " it back. It won't attack, but it still defends.") \
				.allow([HOLD_BACK]).until(Trigger.HELD_BACK).at(Target.PLAYER_ROW, Place.BOTTOM),
		TutorialStep.new(Trigger.HELD_BACK, "Held back",
				"%s it again to let it attack. End your turn when you're ready." % click) \
				.allow([HOLD_BACK, END_TURN]).until(Trigger.TURN_ENDED, PLAYER).at(Target.END_TURN, Place.BOTTOM).with_hand_size(2),
		# --- Round 5, night: discarding ---
		TutorialStep.new(Trigger.TURN_STARTED, "Discarding",
				"Once a turn you may drop a card you don't want on"
				+ " your discard pile, and your hand will refill next turn. Discard Ward Charm. In the day"
				+ " it lowers its creature's damage and it's not useful to play now.", PLAYER) \
				.allow([DISCARD]).until(Trigger.DISCARDED).at(Target.DISCARD_PILE, Place.TOP),
		# End Turn too: if the player discarded the creature and has none left
		# in play, the card left can't be played.
		TutorialStep.new(Trigger.DISCARDED, "Discarded",
				"Now play the card left in your hand.") \
				.allow([PLAY, END_TURN]).until(Trigger.CARD_PLAYED).at(Target.HAND, Place.TOP),
		TutorialStep.new(Trigger.CARD_PLAYED, "Over to you",
				"That's the basics! Also remember that ending a turn without playing a card makes the monster stronger,"
				+ " and running out of cards with no creature left loses the fight. Finish off the"
				+ " monster!") \
				.allow_all(),
		# --- Whenever it first happens ---
		TutorialStep.new(Trigger.REVEALED, "A hidden card",
				"The monster ran out of life! It heals, and reveals one of its hidden cards, which"
				+ " makes it stronger. This one gives it thorns. Once no card is hidden, it glows red."
				+ " Kill it once more to win!") \
				.at_any_time().at(Target.MONSTER_ROW, Place.BOTTOM),
		# Explains what the tutorial's fight can't show: its monster is
		# COMMON with one hidden card, and the player always has a creature.
		TutorialStep.new(Trigger.REVEALED, "Stronger monsters",
				"Rarer monsters hide more cards. Deal several full lives' worth of damage in one"
				+ " round and the monster reveals that many cards at once. If it attacks while your"
				+ " row is empty, you discard a card from your hand for each of its cards, hidden or"
				+ " revealed.") \
				.at_any_time().at(Target.MONSTER_ROW, Place.BOTTOM).shown_after(0.0),
	]
