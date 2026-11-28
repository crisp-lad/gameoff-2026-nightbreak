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
## The music is a track (MAIN on the main menu, BASE in a fight) with, in a
## fight, layers on top (LAYERS; see play_music()): a day and a night layer
## (DAY, NIGHT), of which only the current shift's is heard, each shift
## (EventBus.shifted) crossfading to it, and the BOSS layer, heard only in the
## boss fight.
##
## It plays on while the game is paused (PauseMenu).
##
## While `enabled` is false nothing plays: the simulator turns it off, like
## Animations, so simulated games don't spend time on sounds.

## Emitted for each sound effect play_sfx() plays (not while disabled), so
## tests can check which events make which sound.
signal sfx_played(id: Sfx)

enum Sfx { BUTTON, CARD_PICK_UP, CARD_DRAW, CARD_PLAY, HIT, KILL, SHIFT, TURN_START, REVEAL, WIN, LOSE }
enum Music { MAIN, BASE, BOSS, DAY, NIGHT }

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
## Looped in their import settings (MAIN loops back to 5 seconds in, past its
## intro: loop_offset). The layers (DAY, NIGHT, BOSS) are as long as BASE,
## so they stay in step with it.
const MUSIC_STREAMS : Dictionary[Music, AudioStream] = {
	Music.MAIN: preload("res://assets/music/main.ogg"),
	Music.BASE: preload("res://assets/music/base.ogg"),
	Music.BOSS: preload("res://assets/music/boss.ogg"),
	Music.DAY: preload("res://assets/music/day.ogg"),
	Music.NIGHT: preload("res://assets/music/night.ogg"),
}
## The layers played over a fight's track, silent until faded in.
const LAYERS : Array[Music] = [Music.DAY, Music.NIGHT, Music.BOSS]
## The layer heard over a fight's track in each shift.
const SHIFT_LAYERS : Dictionary[Shift.Type, Music] = {
	Shift.Type.DAY: Music.DAY,
	Shift.Type.NIGHT: Music.NIGHT,
}
## Seconds a track fades in, and a layer fades in or out over.
const MUSIC_FADE := 1.0
const LAYER_FADE := 1.5

## How many copies of one sound effect can play at once. A combat with many
## hits then plays them overlapping, without one sound getting ever louder.
const SFX_POLYPHONY := 4
## How far play_sfx() varies a sound's pitch at random by default, as a
## fraction of it, so a sound repeated quickly doesn't sound mechanical.
const PITCH_JITTER := 0.05

## False plays nothing (see the class comment). Whoever turns it off turns it
## back on.
var enabled := true

# One player per sound effect (max_polyphony lets it overlap itself).
var _sfx_players : Dictionary[Sfx, AudioStreamPlayer] = {}
var _track_player : AudioStreamPlayer
var _track_fade : Tween
# One player per layer (LAYERS), its fade, and the volume (0 or 1) it is at
# or fading to.
var _layer_players : Dictionary[Music, AudioStreamPlayer] = {}
var _layer_fades : Dictionary[Music, Tween] = {}
var _layer_volumes : Dictionary[Music, float] = {}

# --- Lifecycle ---

func _ready() -> void:
	# The music and the button sounds go on while the pause menu (PauseMenu)
	# pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id : Sfx in SFX_STREAMS:
		_sfx_players[id] = _add_player(SFX_BUS, SFX_STREAMS[id])
		_sfx_players[id].max_polyphony = SFX_POLYPHONY
	_track_player = _add_player(MUSIC_BUS)
	for layer : Music in LAYERS:
		_layer_players[layer] = _add_player(MUSIC_BUS, MUSIC_STREAMS[layer])

	EventBus.game_started.connect(_on_game_started)
	EventBus.shifted.connect(_on_shifted)
	EventBus.card_drawn.connect(_on_card_drawn)
	EventBus.card_played.connect(_on_card_played)
	EventBus.hit.connect(play_sfx.bind(Sfx.HIT).unbind(1))
	EventBus.killed.connect(play_sfx.bind(Sfx.KILL).unbind(1))
	EventBus.shifted.connect(play_sfx.bind(Sfx.SHIFT).unbind(1))
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.game_ended.connect(_on_game_ended)

func _add_player(bus: StringName, stream: AudioStream = null) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.stream = stream
	add_child(player)
	return player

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

## Plays track `id` (MAIN or BASE), fading it in. BASE starts every layer
## (LAYERS) with it, silent until faded in, so they keep in step with it; MAIN
## stops them. Does nothing if `id` is already playing, so a new fight
## (game_started) carries the music on instead of restarting it.
func play_music(id: Music) -> void:
	if not enabled or is_playing_music(id):
		return
	_track_player.stream = MUSIC_STREAMS[id]
	_track_player.volume_linear = 0.0
	_track_player.play()
	if _track_fade != null:
		_track_fade.kill()
	_track_fade = create_tween()
	_track_fade.tween_property(_track_player, ^"volume_linear", 1.0, MUSIC_FADE)
	for layer : Music in LAYERS:
		_fade_layer(layer, 0.0, 0.0)
		_layer_players[layer].volume_linear = 0.0
		_layer_players[layer].stop()
		if id == Music.BASE:
			_layer_players[layer].play()

## True while track or layer `id` is playing (a layer also while silent).
func is_playing_music(id: Music) -> bool:
	var player := _layer_players[id] if _layer_players.has(id) else _track_player
	return player.playing and player.stream == MUSIC_STREAMS[id]

## True while layer `id` is playing and heard, or fading in.
func is_layer_heard(id: Music) -> bool:
	return is_playing_music(id) and _layer_volumes.get(id, 0.0) > 0.0

# Fades in the BOSS layer in the boss fight, out in any other.
# Run.monster is set before the game starts (Game._ready()); read as is, not
# with RunManager.get_run(), which would start and save a run when there is
# none (tests).
func _on_game_started() -> void:
	play_music(Music.BASE)
	var run := RunManager.run
	_fade_layer(Music.BOSS, 1.0 if run != null and run.is_boss_fight() else 0.0)

# Crossfades to the new shift's layer.
func _on_shifted(shift: Shift.Type) -> void:
	for layer : Music in SHIFT_LAYERS.values():
		_fade_layer(layer, 1.0 if layer == SHIFT_LAYERS[shift] else 0.0)

# Fades layer `id` to `volume` (linear) over `seconds`.
func _fade_layer(id: Music, volume: float, seconds := LAYER_FADE) -> void:
	if not enabled:
		return
	if _layer_fades.has(id):
		_layer_fades[id].kill()
	_layer_volumes[id] = volume
	_layer_fades[id] = create_tween()
	_layer_fades[id].tween_property(_layer_players[id], ^"volume_linear", volume, seconds)
