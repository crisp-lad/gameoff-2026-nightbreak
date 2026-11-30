## Tells the player the game is over, whether they won and why, and how many
## monsters they have defeated this run, when EventBus.game_ended is emitted.
## The button moves the run on: after a win, on to the next monster
## (RunManager.continue_run()); after a loss, New Game starts a new run
## (RunManager.end_run()), as the main menu's does (MainMenu.NEW_GAME_TEXT). After a loss, a Retry Fight button also offers
## to fight the same monster again with the same deck, as often as the
## player likes (RunManager.retry_fight()), and a Main Menu button goes back
## to the main menu (MainMenu). The run stays saved as it was when this
## fight started (a loss keeps the save, RunManager), so Continue tries the
## fight again, as the pause menu's Quit to Menu does (PauseMenu).
##
## Before it shows, `unlock_dialog` announces what the player just unlocked
## (UnlockDialog.announce()), one unlock after the other, e.g. the first
## unlocked cards, then the deck builder after their first lost run; this
## dialog opens once the player has closed the last. RunManager counts the
## game before this dialog shows it. The unlocks come first because this
## dialog is exclusive: no window outside it can open over it.
##
## Defeating the boss wins the whole game: instead of this dialog, the
## credits roll (RunManager.win_run()) after CREDITS_DELAY (_roll_credits()).
##
## While the monster's card tears up on screen (MonsterDefeat), this dialog
## waits for it to finish. The credits don't: their delay, counted from the
## boss's defeat, outlasts it.
##
## Once the run's scheduled monsters are defeated (Run.can_fight_boss()), a
## win also shows a Fight Boss button and a note saying what it does: it
## moves the run on to the boss instead, while Next Monster fights another
## LEGENDARY monster first (Run.EXTRA_RARITY) to grow the deck. The button
## looks menacing next to the plain Next Monster (_style_boss_button()).
##
## After a win against a monster other than the boss it also shows two tabs:
## On either tab, right-clicking or long-pressing a card (CardPress) shows it
## large in `viewer`, with its keywords: this dialog hides meanwhile, since
## it is exclusive and the viewer couldn't open over it, and comes back as
## it was once the viewer closes (CardViewer.show_card_from()).
## - Reward: the reward cards (Run.pick_rewards()). The player clicks one to
##   pick it, which makes it glow; clicking it again picks none, which skips
##   the reward. While the deck has no room for another card
##   (Run.has_room()), no reward can be picked: the reward cards are faded and
##   the note says to remove a card first.
## - Deck: the run's deck, sorted like the draw pile (Deck.sorted_for_view()).
##   The player may click one card to remove it from the deck, which fades it;
##   clicking it again, or another card, changes their mind. The card is only
##   removed when the run moves on.
##
## After such a win the Status label above the buttons says what pressing
## either will do (get_status_text()): take the picked reward or skip it, and
## remove the chosen card.
##
## Its Combat Log button opens the fight's combat log (combat_log_dialog), so
## the player can still copy or save it for a bug report once the game is
## over. That log window is this dialog's own child: this dialog is
## exclusive, and only a window inside it can open over it.
##
## Its content (the Message label, the Tabs and the Status label) is built
## in
## code: an AcceptDialog lays every child over its own dialog_text label, so
## the text is in Message instead.
class_name GameOverDialog extends AcceptDialog

const TITLES : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: "Victory",
	Side.Type.MONSTER: "Defeat",
}
## The OK button's text: whether the run goes on (GameResult.continues_run()).
const BUTTON_TEXTS : Dictionary[bool, String] = {
	true: "Next Monster",
	false: MainMenu.NEW_GAME_TEXT,
}
const MESSAGES : Dictionary[GameResult.Type, String] = {
	GameResult.Type.MONSTER_DEFEATED: "Choose a reward and card to remove from your deck.",
	GameResult.Type.OUT_OF_CARDS: "Your hand and deck are both empty and no creature of yours is left in play. The monster wins.",
	GameResult.Type.BOSS_DEFEATED: "You defeated the boss and won the game!",
}
## Shared with the tutorial's own loss window (Tutorial) and the pause
## menu (PauseMenu).
const RETRY_TEXT := "Retry Fight"
## The custom action of the Retry Fight button.
const RETRY_ACTION := &"retry"
const MENU_TEXT := "Main Menu"
## The custom action of the Main Menu button.
const MENU_ACTION := &"menu"
const FIGHT_BOSS_TEXT := "FIGHT BOSS"
## The custom action of the Fight Boss button.
const FIGHT_BOSS_ACTION := &"fight_boss"
const COMBAT_LOG_TEXT := "Combat Log"
## The custom action of the Combat Log button.
const COMBAT_LOG_ACTION := &"combat_log"
## The Fight Boss button's look: dark blood red per state, a border and a
## pulsing glow in the BOSS rarity's border color (CardFace.RARITY_COLORS),
## bone-white outlined letters and the red-eyed horned skull of a monster's
## last life. It is larger than the other buttons: BOSS_FONT_SCALE times the
## theme's font size and BOSS_EXTRA_PADDING more than the theme's padding on
## each side (so it stays tall enough to tap on a phone).
const BOSS_BUTTON_COLORS : Dictionary[StringName, Color] = {
	&"normal": Color(0.32, 0.02, 0.06),
	&"hover": Color(0.5, 0.04, 0.09),
	&"pressed": Color(0.18, 0.0, 0.03),
}
const BOSS_FONT_COLOR := Color(1.0, 0.9, 0.82)
const BOSS_FONT_OUTLINE_COLOR := Color(0.1, 0.0, 0.02)
const BOSS_FONT_OUTLINE_SIZE := 6
const BOSS_FONT_SCALE := 1.3
## Added to the theme's horizontal and vertical padding.
const BOSS_EXTRA_PADDING := Vector2(16.0, 6.0)
const BOSS_BORDER_WIDTH := 3
const BOSS_CORNER_RADIUS := 6
const BOSS_ICON : Texture2D = preload("res://assets/cards/monster_card_last_life.svg")
## The icon's width, in multiples of the button's font size.
const BOSS_ICON_SCALE := 1.5
## The glow grows from BOSS_GLOW_MIN to BOSS_GLOW_MAX pixels and back every
## BOSS_GLOW_PERIOD seconds, while animations are on (Animations).
const BOSS_GLOW_MIN := 4
const BOSS_GLOW_MAX := 18
const BOSS_GLOW_PERIOD := 1.6
## How long the board stays on screen after the boss is defeated, while its
## card tears up (MonsterDefeat), before the credits roll.
const CREDITS_DELAY := 3.0
const BOSS_NOTE_TEXT := "Fight the boss to win the game, or keep fighting monsters to grow your deck."
## Follows the result's message: on the same line after a win, on its own
## line after a loss, whose message is too long for both to fit across a
## phone's viewport.
const DEFEATED_TEXT := "Monsters defeated this run: %d."
const DEFEATED_SEPARATORS : Dictionary[Side.Type, String] = {
	Side.Type.PLAYER: " ",
	Side.Type.MONSTER: "\n\n",
}
const DECK_TAB := "Deck (%d)"
const REWARD_TEXT := "Choose a card to add to your deck."
const DECK_FULL_TEXT := "Your deck is full (%d cards). Remove a card in the Deck tab first."
## The Status label after a win: the choices the button applies, joined by
## " and ", as a sentence.
const TAKE_FORMAT := "take %s"
const SKIP_REWARD_TEXT := "skip the reward"
const SKIP_FULL_TEXT := "skip the reward (your deck is full)"
const REMOVE_FORMAT := "remove %s"
const REMOVE_TEXT := "You may choose a card to remove from your deck:"
const REMOVING_TEXT := "%s will be removed from your deck."
## Added to both tabs' notes: how to see a card large (_view()), by
## right-click, or by long press on a phone (MobileUi).
const VIEW_HINT := " %s a card to see its description."
## How a deck card chosen for removal, and a reward that can't be picked,
## are shown.
const FADED_MODULATE := Color(1.0, 1.0, 1.0, 0.35)
## Space between the reward cards, wide enough for a picked card's glow
## (CardHighlight.GLOW_WIDTH, scaled by the reward scale). The dialog's other
## parts are UiTheme.SPACING apart.
const REWARD_SPACING := 32
## How large the reward cards are shown, so they can be read: larger on a
## phone (MobileUi), as large as lets the dialog fit in the viewport.
const REWARD_SCALE := 1.5
const MOBILE_REWARD_SCALE := 1.4
## The room the deck's cards take (CardGrid), DECK_PADDING around them: off
## a phone 6 columns and a row and a half at DECK_CARD_SCALE, the rest
## scroll. On a phone they are scaled between the two scales, as tall as the
## reward tab. Either way the whole dialog, its frame and title bar
## (UiTheme.frame_rect()) included, still fits in the viewport.
const DECK_GRID_SIZE := Vector2(1202.0, 480.0)
const DECK_CARD_SCALE := 1.0
const DECK_PADDING := 16
const MOBILE_DECK_GRID_SIZE := Vector2(1728.0, 420.0)
const MOBILE_DECK_MIN_SCALE := 1.25
const MOBILE_DECK_MAX_SCALE := 2.0

## The combat log window the Combat Log button opens, a child of this
## dialog. Set in the scene.
@export var combat_log_dialog : CombatLogDialog
## Shows a reward or deck card large (_view()). Set in the scene; without
## one, cards can't be viewed.
@export var viewer : CardViewer
## Says what the game just unlocked, before this dialog shows; null while
## nothing was unlocked. A sibling of this dialog.
var unlock_dialog : UnlockDialog

var _message : Label
var _tabs : TabContainer
var _reward_note : Label
var _rewards : HBoxContainer
var _deck_note : Label
var _deck : CardGrid
var _status : Label
var _boss_note : Label
var _boss_button : Button
var _retry_button : Button
var _menu_button : Button
var _log_button : Button
# Whether the run goes on after the game shown (GameResult.continues_run()).
var _continues := false
# The reward card the player picked, null until they pick one.
var _picked : CardData
# The shown deck card the player chose to remove, null if none.
var _removed : Card
# The last press on a reward card: a click picks it, a long press shows it.
var _press : CardPress

# --- Lifecycle ---

func _ready() -> void:
	# Only the button closes it: the game can't go on once it is over. An
	# empty close icon hides the title bar's close button, and with it the
	# spot that takes the click.
	dialog_close_on_escape = false
	add_theme_icon_override(&"close", ImageTexture.new())
	EventBus.game_ended.connect(show_result)
	confirmed.connect(_move_on.bind(false))
	_boss_button = add_button(FIGHT_BOSS_TEXT, false, FIGHT_BOSS_ACTION)
	_boss_button.name = "FightBossButton"
	_style_boss_button()
	_retry_button = add_button(RETRY_TEXT, false, RETRY_ACTION)
	_retry_button.name = "RetryButton"
	_menu_button = add_button(MENU_TEXT, false, MENU_ACTION)
	_menu_button.name = "MainMenuButton"
	_log_button = add_button(COMBAT_LOG_TEXT, false, COMBAT_LOG_ACTION)
	_log_button.name = "CombatLogButton"
	for button : Button in [get_ok_button(), _boss_button, _retry_button, _menu_button, _log_button]:
		Audio.bind_button(button)
	custom_action.connect(_on_custom_action)
	_build_content()

func _build_content() -> void:
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override(&"separation", UiTheme.SPACING)
	add_child(content)
	_message = _add_label(content, "Message")
	_tabs = TabContainer.new()
	_tabs.name = "Tabs"
	# The same size on either tab, so switching tabs doesn't resize the dialog.
	_tabs.use_hidden_tabs_for_min_size = true
	content.add_child(_tabs)
	var reward_tab := _add_tab("Reward")
	_reward_note = _add_label(reward_tab, "Note", true)
	_rewards = HBoxContainer.new()
	_rewards.name = "Rewards"
	_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards.add_theme_constant_override(&"separation", REWARD_SPACING)
	reward_tab.add_child(_rewards)
	_press = CardPress.new(_rewards)
	var deck_tab := _add_tab("Deck")
	_deck_note = _add_label(deck_tab, "Note", true)
	_deck = CardGrid.new()
	_deck.name = "Cards"
	_deck.padding = DECK_PADDING
	_deck.card_clicked.connect(_choose_removal)
	_deck.card_viewed.connect(_view)
	deck_tab.add_child(_deck)
	_boss_note = _add_label(content, "BossNote", true)
	_boss_note.text = BOSS_NOTE_TEXT
	_status = _add_label(content, "Status", true)

# Adds a tab named `tab_name` to the Tabs and returns it.
func _add_tab(tab_name: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = tab_name
	tab.add_theme_constant_override(&"separation", CardGrid.CARD_SPACING)
	_tabs.add_child(tab)
	return tab

# Adds a label named `label_name` to `parent`, its text centered if
# `centered`, and returns it.
func _add_label(parent: Node, label_name: String, centered := false) -> Label:
	var label := Label.new()
	label.name = label_name
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

# --- Result ---

## Shows the dialog for a game that ended with `result`, once the monster's
## defeat has played (MonsterDefeat), or rolls the credits if it won the game.
func show_result(result: GameResult.Type) -> void:
	if result == GameResult.Type.BOSS_DEFEATED:
		_roll_credits()
		return
	var defeat := MonsterDefeat.get_playing(owner)
	if defeat != null:
		await defeat.finished
	var winner := GameResult.winner(result)
	_continues = GameResult.continues_run(result)
	title = TITLES[winner]
	ok_button_text = BUTTON_TEXTS[_continues]
	# The run only records this game's win once the button is pressed.
	var won := winner == Side.Type.PLAYER
	var defeated := RunManager.get_run().defeated.size() + (1 if won else 0)
	_message.text = MESSAGES[result] + DEFEATED_SEPARATORS[winner] + DEFEATED_TEXT % defeated
	_tabs.visible = _continues
	_status.visible = _continues
	_retry_button.visible = not won
	_menu_button.visible = not won
	var offers_boss := _continues and RunManager.get_run().can_fight_boss()
	_boss_button.visible = offers_boss
	_boss_note.visible = offers_boss
	if offers_boss:
		_pulse_boss_glow()
	if _continues:
		_show_rewards(RunManager.get_run().pick_rewards())
		_show_deck(RunManager.get_run().deck)
		_tabs.current_tab = 0
		_update_choices()
	unlock_dialog = UnlockDialog.announce(get_parent(), viewer)
	if unlock_dialog != null:
		unlock_dialog.finished.connect(func() -> void: popup_centered())
	else:
		popup_centered()

func _on_custom_action(action: StringName) -> void:
	match action:
		FIGHT_BOSS_ACTION:
			_move_on(true)
		RETRY_ACTION:
			RunManager.retry_fight()
		MENU_ACTION:
			get_tree().change_scene_to_file(MainMenu.SCENE_PATH)
		COMBAT_LOG_ACTION:
			combat_log_dialog.open()

# Moves the run on with the player's choices, to the boss if `fight_boss`,
# or ends it if it doesn't go on.
func _move_on(fight_boss: bool) -> void:
	if _continues:
		RunManager.continue_run(_picked, _get_removed_data(), fight_boss)
	else:
		RunManager.end_run()

# Shows the notes, the faded rewards and the status for what the player has
# chosen.
func _update_choices() -> void:
	var has_room := RunManager.get_run().has_room(_get_removed_data())
	var hint := VIEW_HINT % ("Long-press" if MobileUi.enabled else "Right-click")
	_reward_note.text = (REWARD_TEXT if has_room else DECK_FULL_TEXT % Run.MAX_DECK_SIZE) + hint
	for card in get_reward_cards():
		card.modulate = Color.WHITE if has_room else FADED_MODULATE
	_deck_note.text = (REMOVE_TEXT if _removed == null else REMOVING_TEXT % _removed.data.display_name) + hint
	_status.text = get_status_text()

## After a win the run goes on from, what either button will do: take the picked reward or skip it,
## and remove the chosen card, e.g.
## "Take Grove Warden and remove Dawn Sentry."
func get_status_text() -> String:
	var parts : Array[String] = []
	if _picked != null:
		parts.append(TAKE_FORMAT % _picked.display_name)
	else:
		var has_room := RunManager.get_run().has_room(_get_removed_data())
		parts.append(SKIP_REWARD_TEXT if has_room else SKIP_FULL_TEXT)
	if _removed != null:
		parts.append(REMOVE_FORMAT % _removed.data.display_name)
	var text := " and ".join(parts)
	return text.left(1).to_upper() + text.substr(1) + "."

# --- Boss ---

# Rolls the credits after CREDITS_DELAY, only while the game is the tree's
# current scene, as in the game and the game driver. The simulator and the
# tests add the game under a scene of their own and free it themselves, so
# the scene must not change under them: there a boss win shows nothing.
# Checked before waiting, so no wait outlives a freed game.
func _roll_credits() -> void:
	if get_tree().current_scene != owner:
		return
	await Animations.wait(self, CREDITS_DELAY)
	RunManager.win_run()

## The Fight Boss button, shown once the boss can be fought.
func get_fight_boss_button() -> Button:
	return _boss_button

## The Retry Fight button, shown after a loss.
func get_retry_button() -> Button:
	return _retry_button

## The Main Menu button, shown after a loss.
func get_main_menu_button() -> Button:
	return _menu_button

## The button that opens the combat log (combat_log_dialog).
func get_combat_log_button() -> Button:
	return _log_button

# Gives the Fight Boss button its look (BOSS_BUTTON_COLORS).
func _style_boss_button() -> void:
	var crimson := CardFace.RARITY_COLORS[CardData.Rarity.BOSS]
	for state : StringName in BOSS_BUTTON_COLORS:
		var themed := _boss_button.get_theme_stylebox(state)
		var box := StyleBoxFlat.new()
		box.content_margin_left = themed.get_margin(SIDE_LEFT) + BOSS_EXTRA_PADDING.x
		box.content_margin_top = themed.get_margin(SIDE_TOP) + BOSS_EXTRA_PADDING.y
		box.content_margin_right = themed.get_margin(SIDE_RIGHT) + BOSS_EXTRA_PADDING.x
		box.content_margin_bottom = themed.get_margin(SIDE_BOTTOM) + BOSS_EXTRA_PADDING.y
		box.bg_color = BOSS_BUTTON_COLORS[state]
		box.border_color = crimson
		box.set_border_width_all(BOSS_BORDER_WIDTH)
		box.set_corner_radius_all(BOSS_CORNER_RADIUS)
		box.shadow_color = Color(crimson, 0.6)
		box.shadow_size = BOSS_GLOW_MIN
		_boss_button.add_theme_stylebox_override(state, box)
	for color_name : StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		_boss_button.add_theme_color_override(color_name, BOSS_FONT_COLOR)
	_boss_button.add_theme_color_override(&"font_outline_color", BOSS_FONT_OUTLINE_COLOR)
	_boss_button.add_theme_constant_override(&"outline_size", BOSS_FONT_OUTLINE_SIZE)
	_boss_button.icon = BOSS_ICON
	var font_size := roundi(_boss_button.get_theme_font_size(&"font_size") * BOSS_FONT_SCALE)
	_boss_button.add_theme_font_size_override(&"font_size", font_size)
	_boss_button.add_theme_constant_override(&"icon_max_width", roundi(font_size * BOSS_ICON_SCALE))

# Pulses the Fight Boss button's glow (BOSS_GLOW_PERIOD) until the dialog is
# freed with the scene, which is reloaded when it is closed. Purely visual,
# so it doesn't run while animations are off.
func _pulse_boss_glow() -> void:
	var set_glow := func(glow: int) -> void:
		for state : StringName in BOSS_BUTTON_COLORS:
			(_boss_button.get_theme_stylebox(state) as StyleBoxFlat).shadow_size = glow
	UiTheme.pulse(_boss_button, set_glow, BOSS_GLOW_MIN, BOSS_GLOW_MAX, BOSS_GLOW_PERIOD)

# --- Rewards ---

## The reward cards shown, left to right.
func get_reward_cards() -> Array[Card]:
	return CardFrame.get_cards(_rewards)

# Shows a card for each of `rewards` to pick from, none picked.
func _show_rewards(rewards: Array[CardData]) -> void:
	_picked = null
	var card_scale := MOBILE_REWARD_SCALE if MobileUi.enabled else REWARD_SCALE
	for data in rewards:
		var card := Card.create_for_display(data)
		card.pressed.connect(func() -> void:
			_press.start(_rewards.get_global_mouse_position(), _view.bind(card)))
		card.released.connect(func() -> void:
			if _press.end(_rewards.get_global_mouse_position()):
				_pick(card))
		card.secondary_pressed.connect(_view.bind(card))
		_rewards.add_child(CardFrame.create(card, card_scale))

# Picks `card`'s reward and makes it glow instead of the one picked before,
# unless the deck has no room for it. Picks none if it was picked already.
# Either change plays the select sound.
func _pick(card: Card) -> void:
	if card.data == _picked:
		_set_picked(null)
	elif RunManager.get_run().has_room(_get_removed_data()):
		_set_picked(card)
	else:
		return
	Audio.play_sfx(Audio.Sfx.CARD_SELECT)

# Makes `card` (null for none) the picked reward, the only one that glows.
func _set_picked(card: Card) -> void:
	_picked = card.data if card != null else null
	for shown in get_reward_cards():
		shown.highlight_now = shown == card
	_update_choices()

# --- Viewing ---

# Shows `card` large in the viewer, hiding this dialog until it closes.
# Nothing without a viewer.
func _view(card: Card) -> void:
	if viewer != null:
		viewer.show_card_from(self, card)

# --- Deck ---

## The run's deck cards shown in the Deck tab.
func get_deck_cards() -> Array[Card]:
	return _deck.get_cards()

# Shows a card for each of `deck`'s, none chosen for removal.
func _show_deck(deck: Array[CardData]) -> void:
	_removed = null
	_tabs.set_tab_title(1, DECK_TAB % deck.size())
	var cards : Array[Card] = []
	for data in Deck.sorted_for_view(deck):
		cards.append(Card.create_for_display(data))
	if MobileUi.enabled:
		_deck.show_cards(cards, MOBILE_DECK_GRID_SIZE, MOBILE_DECK_MIN_SCALE, MOBILE_DECK_MAX_SCALE)
	else:
		_deck.show_cards(cards, DECK_GRID_SIZE, DECK_CARD_SCALE, DECK_CARD_SCALE)

# Chooses `card` for removal and fades it, or keeps it if it was chosen
# already, with the select sound. A picked reward is dropped when that leaves
# no room for it.
func _choose_removal(card: Card) -> void:
	Audio.play_sfx(Audio.Sfx.CARD_SELECT)
	_removed = null if card == _removed else card
	for shown in get_deck_cards():
		shown.modulate = FADED_MODULATE if shown == _removed else Color.WHITE
	if _picked != null and not RunManager.get_run().has_room(_get_removed_data()):
		_set_picked(null)
	_update_choices()

# The data of the card chosen for removal, null if none.
func _get_removed_data() -> CardData:
	return _removed.data if _removed != null else null
