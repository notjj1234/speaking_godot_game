extends Node
## Plays the generated UI sounds (tools/audio_build/build_sfx.py) on the SFX bus.
## Call Sfx.play(&"correct") etc.; a small pool lets cues overlap.
## Combat sounds (tools/audio_build/build_combat.py -> CombatBank): play_combat(id)
## picks a variant, jitters the pitch, and rate-limits each id.

const CUES: PackedStringArray = ["click", "accept", "correct", "wrong", "error", "listen", "purchase", "phase", "victory"]
const BUS_NAME := "SFX"
const POOL_SIZE := 12
## Combat: pitch jitter (+-), boss ("heavy") pitch and boost, per-id cooldowns.
const COMBAT_JITTER := 0.07
const HEAVY_PITCH := 0.75
const HEAVY_DB := 4.0
const COOLDOWN_SEC := 0.06
const COOLDOWN_BY_FAMILY := {"attack": 0.5, "hurt": 0.3, "death": 1.0}
const FALLBACK := {"weapon": "stick", "enemy": "slime"}
## The hero's girl / boy barks (attack, hurt, death). Off for now: players
## didn't want them. The sounds are still generated; set true to bring them back.
var hero_voices := false

var last_cue: StringName = &""
var _streams: Dictionary = {}
var _counts: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var last_combat_pitch := 1.0
var _combat_streams: Dictionary = {}  # path -> AudioStream
var _combat_counts: Dictionary = {}
var _combat_last_ms: Dictionary = {}
var _combat_last_variant: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cue in CUES:
		var path := "res://audio/sfx/%s.wav" % cue
		if ResourceLoader.exists(path):
			_streams[StringName(cue)] = load(path)
		else:
			print("⚠️ Sfx: missing %s" % path)
	var bus := BUS_NAME if AudioServer.get_bus_index(BUS_NAME) != -1 else "Master"
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = bus
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_pool.append(player)


func play(cue: StringName) -> void:
	var stream: AudioStream = _streams.get(cue)
	if stream == null:
		print("⚠️ Sfx: unknown cue %s" % cue)
		return
	last_cue = cue
	_counts[cue] = int(_counts.get(cue, 0)) + 1
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.pitch_scale = 1.0
	player.volume_db = 0.0
	player.play()


## The id that has sounds: an unknown weapon / enemy kind falls back to the
## stick / slime; anything else comes back unchanged (and won't play).
func resolve_combat(id: StringName) -> StringName:
	var s := String(id)
	if CombatBank.SOUNDS.has(s):
		return id
	var parts := s.split("_")
	if parts.size() >= 3 and FALLBACK.has(parts[0]):
		var alt := "%s_%s_%s" % [parts[0], FALLBACK[parts[0]], parts[parts.size() - 1]]
		if CombatBank.SOUNDS.has(alt):
			return StringName(alt)
	return id


## Plays one variant of a combat sound. Silent (false) while the challenge mic
## listens (nothing may leak into speech recognition), within the id's
## cooldown, or for an unknown id. `heavy`: a boss (lower and louder).
func play_combat(id: StringName, heavy: bool = false) -> bool:
	var key := String(resolve_combat(id))
	var paths: Array = CombatBank.SOUNDS.get(key, [])
	if paths.is_empty():
		print("⚠️ Sfx: no combat sound %s" % id)
		return false
	var wt := get_node_or_null("/root/WordTracker")
	if wt and wt.get("speech_challenge_active"):
		return false
	var now := Time.get_ticks_msec()
	var fam := key.get_slice("_", key.get_slice_count("_") - 1)
	var cd_ms := int(float(COOLDOWN_BY_FAMILY.get(fam, COOLDOWN_SEC)) * 1000.0)
	if _combat_last_ms.has(key) and now - int(_combat_last_ms[key]) < cd_ms:
		return false
	_combat_last_ms[key] = now
	var i := randi() % paths.size()
	if paths.size() > 1 and i == int(_combat_last_variant.get(key, -1)):
		i = (i + 1) % paths.size()
	_combat_last_variant[key] = i
	var path: String = paths[i]
	var stream: AudioStream = _combat_streams.get(path)
	if stream == null:
		stream = load(path) as AudioStream
		if stream == null:
			print("⚠️ Sfx: missing %s" % path)
			return false
		_combat_streams[path] = stream
	_combat_counts[key] = int(_combat_counts.get(key, 0)) + 1
	var pitch := randf_range(1.0 - COMBAT_JITTER, 1.0 + COMBAT_JITTER)
	if heavy:
		pitch *= HEAVY_PITCH
	last_combat_pitch = pitch
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = HEAVY_DB if heavy else 0.0
	player.play()
	return true


## The hero's voice (girl / boy from the look): "attack", "hurt", "death".
func play_voice(event: String) -> bool:
	if not hero_voices:
		return false
	var body := "girl" if LookCatalog.is_girl(PlayerManager.appearance) else "boy"
	return play_combat(StringName("voice_%s_%s" % [body, event]))


func count_combat(id: StringName) -> int:
	return int(_combat_counts.get(String(id), 0))


func reset_cooldowns() -> void:
	_combat_last_ms.clear()


func count(cue: StringName) -> int:
	return int(_counts.get(cue, 0))


func reset_counts() -> void:
	_counts.clear()
	_combat_counts.clear()
	last_cue = &""
