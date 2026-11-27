extends Node

## Autoload: plays the game's music and sound effects, on the Music and SFX
## buses (default_bus_layout.tres). An autoload, not a node in the game scene,
## so the music keeps playing while the scene reloads between fights.
##
## Game events play their sound from here, by listening to EventBus (see
## _ready()), so the game code doesn't call it. Feedback that EventBus doesn't
## announce (a card picked up, a button pressed, a reveal) calls play_sfx()
## or bind_button() directly.
##
## It plays on while the game is paused (PauseMenu).
##
## While `enabled` is false nothing plays: the simulator turns it off, like
## Animations, so simulated games don't spend time on sounds.

## Emitted for each sound effect play_sfx() plays (not while disabled), so
## tests can check which events make which sound.
signal sfx_played(id: Sfx)

enum Sfx { BUTTON, CARD_PICK_UP, CARD_DRAW, CARD_PLAY, HIT, KILL, SHIFT, TURN_START, REVEAL, WIN, LOSE }
enum Music { DAY }

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

const SFX_STREAMS : Dictionary[Sfx, AudioStream] = {
	Sfx.BUTTON: preload("res://assets/sfx/button.wav"),
	Sfx.CARD_PICK_UP: preload("res://assets/sfx/card_pick_up.wav"),
	Sfx.CARD_DRAW: preload("res://assets/sfx/card_draw.wav"),
	Sfx.CARD_PLAY: preload("res://assets/sfx/card_play.wav"),
	Sfx.HIT: preload("res://assets/sfx/hit.wav"),
	Sfx.KILL: preload("res://assets/sfx/kill.wav"),
	Sfx.SHIFT: preload("res://assets/sfx/shift.wav"),
	Sfx.TURN_START: preload("res://assets/sfx/turn_start.wav"),
	Sfx.REVEAL: preload("res://assets/sfx/reveal.wav"),
	Sfx.WIN: preload("res://assets/sfx/win.wav"),
	Sfx.LOSE: preload("res://assets/sfx/lose.wav"),
}
## Looped in their import settings.
const MUSIC_STREAMS : Dictionary[Music, AudioStream] = {
	Music.DAY: preload("res://assets/sfx/day.ogg"),
}

## How many copies of one sound effect can play at once. A combat with many
## hits then plays them overlapping, without one sound getting ever louder.
const SFX_POLYPHONY := 4
## How far play_sfx() varies a sound's pitch at random by default, as a
## fraction of it, so a sound repeated quickly doesn't sound mechanical.
const PITCH_JITTER := 0.05
## Volume a fade starts from or ends at.
const SILENT_DB := -60.0

## False plays nothing (see the class comment). Whoever turns it off turns it
## back on.
var enabled := true

# One player per sound effect (max_polyphony lets it overlap itself).
var _sfx_players : Dictionary[Sfx, AudioStreamPlayer] = {}
var _music_player : AudioStreamPlayer
var _music_fade : Tween

# --- Lifecycle ---

func _ready() -> void:
	# The music and the button sounds go on while the pause menu (PauseMenu)
	# pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id : Sfx in SFX_STREAMS:
		var player := AudioStreamPlayer.new()
		player.stream = SFX_STREAMS[id]
		player.bus = SFX_BUS
		player.max_polyphony = SFX_POLYPHONY
		add_child(player)
		_sfx_players[id] = player
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)

	EventBus.game_started.connect(play_music.bind(Music.DAY))
	EventBus.card_drawn.connect(_on_card_drawn)
	EventBus.card_played.connect(_on_card_played)
	EventBus.hit.connect(play_sfx.bind(Sfx.HIT).unbind(1))
	EventBus.killed.connect(play_sfx.bind(Sfx.KILL).unbind(1))
	EventBus.shifted.connect(play_sfx.bind(Sfx.SHIFT).unbind(1))
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.game_ended.connect(_on_game_ended)

# --- Sound effects ---

## Plays sound effect `id`, its pitch varied at random by up to
## `pitch_jitter` (a fraction of it; 0 plays it as recorded).
func play_sfx(id: Sfx, pitch_jitter := PITCH_JITTER) -> void:
	if not enabled:
		return
	var player := _sfx_players[id]
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()
	sfx_played.emit(id)

## Makes `button` play sound effect `id` whenever it is pressed.
func bind_button(button: BaseButton, id := Sfx.BUTTON) -> void:
	button.pressed.connect(play_sfx.bind(id))

# The player's draws only: the monster has no deck.
func _on_card_drawn(side: Side.Type, _card: CardData) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.CARD_DRAW)

# The player's plays only: the monster plays its whole deck at once on game
# start (Monster.play_starting_cards()), which would be a burst of sounds.
func _on_card_played(side: Side.Type, _card: CardData) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.CARD_PLAY)

func _on_turn_started(side: Side.Type) -> void:
	if side == Side.Type.PLAYER:
		play_sfx(Sfx.TURN_START)

func _on_game_ended(result: GameResult.Type) -> void:
	play_sfx(Sfx.WIN if GameResult.winner(result) == Side.Type.PLAYER else Sfx.LOSE)

# --- Music ---

## Plays track `id`, fading it in over `fade` seconds. Does nothing if it is
## already playing, so a new fight (game_started) carries the music on
## instead of restarting it.
func play_music(id: Music, fade := 1.0) -> void:
	if not enabled or is_playing_music(id):
		return
	if _music_fade != null:
		_music_fade.kill()
	_music_player.stream = MUSIC_STREAMS[id]
	_music_player.volume_db = SILENT_DB
	_music_player.play()
	_music_fade = create_tween()
	_music_fade.tween_property(_music_player, ^"volume_db", 0.0, fade)

## True while track `id` is playing.
func is_playing_music(id: Music) -> bool:
	return _music_player.playing and _music_player.stream == MUSIC_STREAMS[id]
